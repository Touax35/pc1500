# Memo: pin VC conversion of the LH5810 testbench, and why it fails

**Written for:** the project owner, to decide the next step.
**Status:** resolved on 2026-11-12. The section 6 fix is applied and all 39 test
cases pass. See section 9. Sections 1 to 8 describe the failure as it was found.
**Date:** 2026-11-12.

## 1. Summary

The testbench was changed so that the test controller no longer uses the
`Obs_*` and `Drv_*` ports. Pin reads, pin drives and the pin monitors now go
through the transaction interface of a new VC, `components/tb/VC/vcLH5810Pins.vhd`.

The regression no longer passes. Of the 39 test cases run, 10 fail or have no
verdict. One of the 29 passes is not valid (TC-LH5810-1404, see section 5).

The main cause is one line of library behaviour: the two-argument OSVVM
`Send(TransRec, Data)` erases the selector (`ParamToModel`) of the
transaction. Every drive and every control command therefore reaches the VC
with an undefined selector, and the VC treats it as "IRQ". The pull-up drives
never reach the port pins, and the sample-offset, clear and monitor-enable
commands are lost. The fix is a one-line change in the helper package (section 6).
It has not been applied yet.

## 2. What was changed

| File | Change |
|---|---|
| `components/tb/VC/vcLH5810Pins.vhd` | New VC. Pin GET and CHECK, drive SEND, and three monitors: PC changes while PΦ is high, CL0 transition count, and the simulation time of the last CL0 transition. Also a sample offset (`SEND_SAMPLE`) and a monitor clear (`SEND_CLEAR`). |
| `components/tb/TestCtrl/LH5810_TbPkg.vhd` | Helper procedures `PinGet`, `PinCheck`, `PinDrive`, `PinControl`, `QueryCount`, and function `IntToSlv`. Selector constants `PIN_*`, `DRV_*`, `CTRL_*`, `Q_*`. |
| `components/tb/LH5810/tbLH5810.vhd` | Signal `PinsRec` (32-bit data, 4-bit selector). `Pins_VC` instance connects the VC to the DUT pins and to `IRQ`, `PA_PULL`, `PB_PULL`. `TestCtrl_LH5810` now takes `PinsRec` instead of the `Obs_*`/`Drv_*` ports. |
| `components/tb/TestCtrl/TestCtrl_LH5810.vhd` | Entity ports: `Obs_*`/`Drv_*` replaced by `PinsRec`. |
| `components/tb/TestCtrl/TC_LH5810_S01.vhd`, `..._S12.vhd`, `..._S13.vhd`, `..._S14.vhd` | Call sites converted to the helpers. The S14 PC monitor process was removed. `measure_next_toggle` now uses VC timestamps. TC-1405 takes absolute toggle times as `t0 + dt`. |
| `tools/run_tests.sh` | `vcLH5810Pins` added to the VC compile list. |
| `BUILD.md`, `PLAN.md` | Text updated for the VC (earlier turns). |

`components/tb/TestCtrl/TestCtrl_LH5810.vhd` (the `UartTest1` and `TC_00x` architectures) has no body
changes. Its only matches for `Obs_`/`Drv_` were in the entity header.

## 3. Results (regression run, `tools/run_tests.sh`)

Failing or without verdict:

| Test case | Result | Symptom in log |
|---|---|---|
| TC-LH5810-104 | FAIL (9 of 15) | SD0 reads `00` where `FF`, `AA`, `55` are expected. Stop bit reads 0. |
| TC-LH5810-109 | FAIL (2) | `MSK` bit 5 (PB7) reads `H`, expected `0`. |
| TC-LH5810-114 | FAIL (5) | PA read gives `FF`, expected the driven pattern. |
| TC-LH5810-116 | FAIL (5) | PB read gives `FF`, expected the driven pattern. |
| TC-LH5810-117 | FAIL (1) | CL0 timing check (see section 4). |
| TC-LH5810-1202 | FAIL (1) | D0–D7 not high-impedance in the sampled windows. |
| TC-LH5810-1305 | FAIL (1) | Input mode: OPA read gives `FF`, expected `69`. |
| TC-LH5810-1306 | FAIL (1) | Input mode: OPB read gives `FF`, expected `96`. |
| TC-LH5810-1403 | FAIL (2) | PA and PB reads give `FF`, expected `96` and `69`. |
| TC-LH5810-1405 | FAIL (4) | "the neighbouring operation does not reset the divider". |

Passing, and unaffected: the register tests (100–103, 105, 107–108, 110–113,
115), 1200, 1201, 1203, 1301–1304, 1307, 1400–1402, UartTest1, and TC_001 to
TC_004 (legacy architectures). Before this conversion, `PLAN.md` recorded 34 of
the 36 Phase 1 tests as passing (TC-106 and TC-1300 deferred). A clean baseline run was not repeated in this session,
so "unaffected" is an inference from the logs, not a measurement.

## 4. Root cause (confirmed)

### 4.1 Mechanism

`vendor/OsvvmLibraries/Common/src/StreamTransactionPkg.vhd`:

- `LocalSend` (lines 1775–1791) builds the selector as
  `LocalParam : ... := (others => '-')` (line 1782), copies in the `Param`
  argument (line 1784), and writes `TransactionRec.ParamToModel <=
  SafeResize(LocalParam, ...)` (line 1787).
- The two-argument `Send(TransRec, Data)` calls `LocalSend` with `Param = ""`.
  So the selector is written as all `-`, which means "don't care".
- The three-argument `Send(TransRec, Data, Param)` (line 1794) passes `Param`
  through, so the selector survives.

`PinDrive` and `PinControl` in `LH5810_TbPkg.vhd` set `PinsRec.ParamToModel`
and then call the two-argument `Send`. The selector is erased before the VC
sees the transaction.

### 4.2 Evidence from the simulation

A temporary report in the VC (since removed) printed each transaction:

```
@10ns      DBG op=send param=- data=00000000
@10ns      DBG op=send param=- data=000000FF
@194970ns  DBG op=send param=- data=00000005
@195us     DBG op=get  param=4 data=00000005
```

Every SEND shows `param=-`. GET keeps its selector (`param=4`), because
`Get` does not go through `LocalSend`. The log also has two
`NUMERIC_STD.TO_INTEGER: metavalue detected, returning 0` warnings, at 10 ns and at 194970 ns.
These are the `to_integer(unsigned(ParamToModel))` calls in the VC's SEND branch.
They return 0, so every SEND goes to `SEND_IRQ` (selector 0).

### 4.3 What the erased selector does

| Command (helper) | Intended target | What the VC does |
|---|---|---|
| `PinDrive(DRV_PA_PULL, ...)` | PA_PULL | Drives IRQ with bit 0 of the data. PA_PULL stays `H`. |
| `PinDrive(DRV_PB_PULL, ...)` | PB_PULL | Drives IRQ with bit 0 of the data. PB_PULL stays `H`. |
| `PinDrive(DRV_IRQ, ...)` | IRQ | Correct by accident (selector 0). |
| `PinControl(CTRL_SAMPLE, 5)` | Sample offset 5 ns | Lost. The offset stays at 0. |
| `PinControl(CTRL_CLEAR, 0)` | Clear monitor baseline | Lost. Counts are never reset. |
| `PinControl(CTRL_MON_PHI, 1)` | Enable PC monitor | Lost. The monitor never runs. |

Each row explains some of the failures in section 3:

- **114, 116, 1305, 1306, 1403:** the pull-up drive never reaches the pins, so a
  CPU read of PA or PB sees the default pull-up `H` (read as `FF`).
  This is the clearest single symptom.
- **104, 1202 (probable):** the sample offset was never set, so pins are
  sampled exactly on the clock edge, where SD0 and D are changing. The
  start-bit and data sampling in TC-104 would then be wrong. This is consistent
  with the log but has not been checked by fixing the cause and re-running.
- **117, 1405 (probable):** the clear never happens, so the toggle counter
  already holds counts from earlier activity. The measurement then returns an
  old toggle time, and the timing checks fail. This is consistent with the log
  but not yet confirmed.
- **109:** the PB7 pull-up is not applied (same cause as 114/116). The IRQ bit
  passes by accident, because IRQ is driven correctly.

### 4.4 The metavalue at 10 ns

The first `PinDrive` runs in the process initialisation at time 0. That is the
earliest use of the selector, so the first warning appears there. The same
warning at 194970 ns comes from the first `PinDrive` in TC-104.

## 5. Other findings

1. **TC-LH5810-1404 PASSES WITHOUT TESTING ANYTHING.** Its monitor is enabled by
   `PinControl(CTRL_MON_PHI, 1)`, which is lost (section 4.3). The counter is
   therefore always 0, and the check `viol = 0` is always true. The PASS for 1404
   is not valid and must not be counted until the fix is applied and the
   monitor is shown to detect a violation (mutation check).
2. **The CPU-side reads of the port pins are not in question.** The `GET` path
   works: selectors survive and the logs show correct `param=4`.
3. **Sampling timing has changed.** The old tests read live signals at the
   instant of the call. A VC transaction is acknowledged on a clock edge, so the
   read happens one clock later than before. TC-104 and TC-1202 depend on the
   sample phase. The offset mechanism (`CTRL_SAMPLE`) is what is meant to fix
   this, but it is itself one of the lost commands.
4. **The VC still lacks a checker for high-impedance pins** beyond the raw
   `GET` value. TC-1202 compares the raw value with `"ZZZZZZZZ"`, which is
   correct only if the sample phase is right (item 3).

## 6. Proposed fix (not yet applied)

Change `PinDrive` and `PinControl` in `components/tb/TestCtrl/LH5810_TbPkg.vhd` to call the
three-argument `Send`, passing the selector as `Param`:

```vhdl
-- PinDrive
Send(PinsRec, SafeResize(Value, 32), IntToSlv(Target, 4));
-- PinControl
Send(PinsRec, IntToSlv(Value, 32), IntToSlv(Control, 4));
```

and remove the separate `PinsRec.ParamToModel <= ...` assignments. The VC
does not change. The GET helpers (`PinGet`, `QueryCount`) are correct as
written.

Then re-run `tools/run_tests.sh` and check:

- The ten failing cases above pass, or each failure has a new, specific cause
  recorded here.
- TC-1404 passes **and** a deliberately broken monitor (for example, the
  enable forced to 0) makes it fail.
- TC-104 and TC-1202 pass with the sample offset in place. If they still fail,
  the sample-phase analysis in section 5, item 3 is the next thing to check.

## 7. Open questions

- Should the regression stop on the first failing section, or run them all?
  (It runs them all today.)
- The high-impedance (`'Z'`) check in TC-1202 compares raw values. Should the
  VC add a dedicated high-impedance query so the test does not depend on the
  sample phase?
- The monitor-based checks (117, 1404, 1405) were the reason for the VC
  monitors. Is a VC-side timestamp accurate enough for the 640 ns period check
  in 1405, or should the monitor record every edge time?

## 8. What is needed to finish

1. Apply the section 6 fix and re-run.
2. Fix any failure that remains; record its cause in this memo.
3. Mutation-check TC-1404 (section 5, item 1).
4. Update `PLAN.md` phase 1 status, which currently says 34 of 36 pass, to
   the new result.

## 9. Resolution

**Fix applied** in `components/tb/TestCtrl/LH5810_TbPkg.vhd` only. `vendor/` is unchanged.
`PinDrive` and `PinControl` now call the three-argument `Send` and pass the
selector as `Param`. The separate `ParamToModel` assignments are gone.

```vhdl
Send(PinsRec, SafeResize(Value, 32), IntToSlv(Target, 4));   -- PinDrive
Send(PinsRec, IntToSlv(Value, 32),   IntToSlv(Control, 4));  -- PinControl
```

**Result** (`tools/run_tests.sh`): 39 passed, 0 failed. This covers every case
in section 3. The log has no `TO_INTEGER: metavalue` warnings left.

The cases marked "probable" in section 4.3 (104, 1202, 117, 1405) all pass
with this one fix. The lost SEND commands were therefore their only cause, and
the sample-phase concern in section 5, item 3 is handled by `CTRL_SAMPLE`.

**TC-1404 mutation check:** the VC monitor was changed temporarily to count
every PC change while enabled, ignoring PΦ. TC-1404 then failed (1 error of 2),
as it should, because the PΦ latch in the test changes PC. With the VC
restored, TC-1404 passes. The 1404 verdict is now valid.

**Rule for future VCs:** with `StreamRecType`, never set `ParamToModel` before
calling `Send`. Pass the selector as `Send`'s `Param` argument. `Get` keeps a
pre-set `ParamToModel`, which is why the read helpers worked from the start.

Section 7's open questions still stand.
