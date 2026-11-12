# LH5810/LH5811 Verification Plan (OSVVM Edition)

| **Document ID** | VP-LH5810-OSVVM-001 |
|-----------------|---------------------|
| **Version**     | 1.0                 |
| **Date**        | 2024-05-23          |
| **Framework**   | OSVVM (Open Source VHDL Verification Methodology) |
| **Scope**       | RTL Functional & Timing Verification of LH5810/LH5811 I/O Port Controller using VHDL/OSVVM |

---

## 1. Overview & Objectives
This verification plan defines the OSVVM-based testbench architecture, coverage model, sequence composition, and execution strategy to ensure the LH5810/LH5811 RTL design fully satisfies all functional requirements (`LH5810_requirements.md`) and adheres to timing/behavioral specifications (`LH5810_specification.md`).

**Primary Objectives:**
- Verify CPU register access, decode logic, bus arbitration, and flag lifecycle using OSVVM TLM architecture.
- Validate bidirectional port control (DDA/DDB direction, High-Z, latching on PΦ) with generic driver/monitor agents.
- Confirm interrupt generation, masking matrix (`MSK`), edge detection, and IF0/IF1 clear via CPU write sequences.
- Verify clock division ratios, source switching (`G3`), output enable (`G4`), and WAIT controller timing (`tP`, `tA`).
- Ensure serial RX/TX framing, CL1/CL0 sampling alignment, RD/TD flag behavior, and cassette modulation equation validation.
- Confirm post-reset pin states, register initialization, and divider retention using OSVVM `TestRunner` reset sequences.

---

## 2. OSVVM Testbench Architecture
The testbench follows the standard OSVVM hierarchy leveraging generic TLM, reusable agents, and built-in coverage/randomization packages.

```vhdl
entity tb_lh5810 is
end tb_lh5810;

architecture sim of tb_lh5810 is
  -- DUT Instantiation
  component lh5810_dut is
    generic (
      T_WAIT : time := 1 ns;
      T_DATA : time := 1 ns
    );
    port ( ... );
  end component;

  -- OSVVM Core Packages
  library osvvm; use osvvm.osvvm_pkg.all;
  library osvvm; use osvvm.RandomPkg.all;
  library osvvm; use osvvm.ScoreboardPkg.all;
  library osvvm; use osvvm.CovModelPkg.all;
  library osvvm; use osvvm.CovFsmPkg.all;
  library osvvm; use osvvm.CovExprPkg.all;

  -- TLM Generic Agent Types (Driver/Monitor)
  type agent_type is class agent_tlm_generic #(
    width => 8, direction => OSVVM_INOUT_TLM
  );
  
  -- Synchronization & Mailboxes
  shared variable g_sem_clk : Semaphore;
  shared variable g_mb_rx   : Mailbox;
  shared variable g_mb_tx   : Mailbox;

  -- Coverage & Scoreboard Instances
  shared variable g_cov_reg_decode : CovFsmCovModel;
  shared variable g_cov_interrupt    : CovExprCovModel;
  shared variable g_scoreboard       : Scoreboard #(width => 8);

begin

dut_inst : lh5810_dut generic map (...) port map (...);

tb_top : process
  sequence_library_t   seq_lib;
  test_runner_c        runner;
begin
  -- OSVVM TestRunner Initialization
  runner := new_test_runner("lh5810_reg");
  
  -- Coverage Model Initialization
  g_cov_reg_decode.init_fsm(...);
  g_cov_interrupt.expr_init(...);
  
  -- Scoreboard & TLM Ports Binding
  g_scoreboard.init(width => 8);
  -- Bind Driver/Monitor to DUT generic ports
  
  -- Execute Test Sequences
  seq_lib.add(deterministic_decode_seq, "decode");
  seq_lib.add(random_port_toggle_seq,   "port_rand");
  seq_lib.add(interrupt_mask_matrix_seq,"intr_mask");
  seq_lib.add(serial_rx_tx_frame_seq,   "serial");
  seq_lib.add(wait_timing_boundary_seq, "wait_timing");
  seq_lib.add(reset_poweron_seq,        "reset");
  
  runner.execute(seq_lib);
  wait;
end process tb_top;

end architecture sim;
```

### Key OSVVM Components
| **Component**          | **OSVVM Package / Mechanism**              | **Purpose**                                                                 |
|------------------------|--------------------------------------------|-----------------------------------------------------------------------------|
| **Test Orchestration** | `TestRunner`, `SequenceLibrary`            | Hierarchical test execution, coverage-driven selection, deterministic/random switching |
| **Randomization**      | `RandomPkg`, `SeededRand`, `UniformDistC`  | Constrained random stimulus for RS codes, timing delays, interrupt edges    |
| **Coverage Model**     | `CovModelPkg`, `CovFsmPkg`, `CovExprPkg`   | FSM decode coverage, expression ratios (divider/timing), state masking cov  |
| **Scoreboard**         | `ScoreboardPkg`                            | D0–D7 bus alignment, flag lifecycle verification, TLM mismatch reporting    |
| **Synchronization**    | `Semaphore`, `Mailbox`, `Wait on Signal`   | PΦ clocking, serial sampling alignment, interrupt acknowledgment handshakes |
| **Assertions**         | `assertion_pkg`, VHDL native `assert`      | Protocol checks, illegal decode detection, timing window enforcement        |

---

## 3. Verification Methodology & Strategy

| **Requirement Block** | **OSVVM Verification Approach**                                                                 | **Coverage Mechanism**                           |
|-----------------------|-------------------------------------------------------------------------------------------------|--------------------------------------------------|
| **CPU Interface & Decode** | Deterministic sweep of `RS3:RS0` + `CS2:CS0=011` via `SequenceLibrary`. Constrained random for invalid decode rejection. | `CovFsmPkg` (decode state machine), `assert` on illegal combos |
| **Port A / B Control**  | Generic Driver/Monitor with configurable direction toggles. High-Z/input capture latching verified via TLM port comparison. | `CovStatePkg` (direction bit matrix), expression coverage for mixed configs |
| **Interrupt Controller**| Random edge injection on IRQ/PB7 with seeded delays. Mask matrix `(MSK0:3)` enumerated. IF clear sequences bound to CPU write agent. | `CovExprPkg` (16 mask combos), FSM flag lifecycle, assertion on INT timing |
| **Clock & Divider**     | Frequency measurement via clock domain crossing mailboxes. G2:G0/G4 code sweep. Source switch glitch checks. | Expression coverage for all 8 ratios, toggle coverage on G bits |
| **WAIT Controller**     | Combinatorial stimulus on W0/W1 + ME0/ME1. Timing boundary generation via `UniformDistC` delay constraints. DME propagation checked against spec tables. | FSM wait-state coverage, expression `tP`/`tA` mapping, assertion on precharge alignment |
| **Serial RX / TX**      | UART frame generator sequence. Sampling edge alignment constrained to CL1/CL0 rising edges. RD/TD flag lifecycle tied to register loads. | Frame structure coverage, sampling edge FSM, flag clear-on-read expression cov |
| **Cassette Modulation** | Truth-table driven sequence for F6 toggle. FX/FY divider codes enumerated. SD0 waveform verified against `SX0·FX + ~SX0·FY` equation via assertion. | Expression coverage for modulation equation, F0-F5 code mapping coverage |
| **Reset & Init States** | Power-on reset sequence with bounded `RESET` width (<3 vs ≥3 ΦOS). Post-reset pin monitoring via generic monitor agent. Divider retention captured pre/post reset. | State coverage for all pin states, assertion on divider state persistence |

---

## 4. OSVVM Coverage Model Strategy
Coverage is driven by OSVVM's built-in models. All coverage groups are queried via `CovModel.get_coverage()` and scored in the regression report.

| **Coverage Group**          | **OSVVM Package**       | **Points to Cover**                                                                 |
|-----------------------------|-------------------------|-------------------------------------------------------------------------------------|
| `CPU_Decode_FSM`            | `CovFsmPkg`             | All valid RS codes (0–15), R/W=0/1, illegal decode rejection transitions           |
| `Port_Direction_State`      | `CovStatePkg`           | DDA/DDB 0/1 per bit, mixed configs, reset defaults, OPA/OPB latching states        |
| `Interrupt_Mask_Matrix`     | `CovExprPkg`            | All 16 `(MSK3:0)` combinations, edge detection timing, IF clear via CPU write      |
| `Clock_Divider_Expression`  | `CovExprPkg`            | G2:G0 ratio mapping (Φ/1 to Φ/4096), G3 source switch, G4 enable glitch checks    |
| `Wait_Timing_FSM`           | `CovFsmPkg` / `CovExprPkg` | All 8 G7:G5 `tP`/`tA` combos, `W0·ME0 + W1·ME1` detection, DME propagation delay  |
| `Serial_Frame_Lifecycle`    | `CovFsmPkg`             | Start→Data→Stop states, CL1/CL0 sampling edges, RD/TD set/clear transitions        |
| `Modulation_Equation`       | `CovExprPkg`            | F6 toggle, FX/FY codes 000–100, `SD0 = SX0·FX + ~SX0·FY` truth table validation    |
| `Reset_PowerOn_State`       | `CovStatePkg`           | Pin states post-reset, divider retention, high-Z/low/high logic matrix             |

**Coverage Closure Process:**
1. `runner.getCoverage()` queries all bound `CovModel` instances
2. Constraint feedback loop (`RandomPkg`) targets uncovered expression/state points
3. Deterministic fallback sequences injected when CR fails to hit boundary conditions

---

## 5. Execution Plan & Milestones (OSVVM Workflow)

| **Phase** | **Duration** | **OSVVM Activities** | **Entry/Exit Criteria** |
|-----------|--------------|----------------------|--------------------------|
| **1. TB Skeleton & TLM** | Week 1-2 | DUT binding, generic Driver/Monitor setup, Scoreboard/CovModel instantiation, mailbox/semaphore wiring | TB compiles on target simulator, basic clock/reset processes run |
| **2. Sequence Development** | Week 3-4 | `SequenceLibrary` population: deterministic decode sweeps, port toggle sequences, interrupt edge injectors | All directed sequences execute, scoreboard matches golden values |
| **3. Constrained Random & CovModel** | Week 5-7 | `RandomPkg` constraint tuning, coverage gap analysis (`CovModel.get_coverage()`), boundary injection | Functional cov ≥95%, no DRCs on generic port mismatches |
| **4. Timing & Formal Validation** | Week 8-9 | VHDL assertion placement, `wait` timing checks, serial sampling alignment, mod equation assertions | STA zero violations, all assertions clean, formal/corner cases pass |
| **5. Regression & Sign-off** | Week 10 | `TestRunner` sweep, coverage closure at 100%, regression log analysis, REQ satisfaction matrix | 100% COV, zero assertion fires (except intentional catches), release candidate approved |

---

## 6. Pass/Fail Criteria & Coverage Closure
✅ **PASS** when all of the following are met:
- `CovModel.get_coverage()` returns ≥98% across all groups in Section 4
- All VHDL assertions fire 0 times (except documented illegal state catches)
- Scoreboard reports 0 TLM mismatches for D0–D7, flag states, and interrupt assertions
- Generic Driver/Monitor ports are bound correctly with no unconstrained width/direction errors
- `TestRunner` completes all sequences without assertion failures or mailbox timeouts
- All REQ IDs mapped in Section 3 show `Verified` status in regression logs

❌ **FAIL** if:
- Coverage remains <98% after constraint refinement & deterministic fallbacks
- VHDL `wait` timing assertions fail on asynchronous paths (CL1/CL0/PΦ/WAIT)
- Modulation equation assertion fails across any input combination
- Scoreboard reports bus contention or flag lifecycle violations
- Generic port binding errors prevent TB compilation/simulation

---

## 7. Tools & Environment
| **Category**          | **Tools / Framework Support**                          |
|-----------------------|--------------------------------------------------------|
| **Simulators**        | QuestaSim, GHDL, Xcelium, Vivado Simulator, Riviera-PRO (all OSVVM compatible) |
| **OSVVM Packages**    | `osvvm_pkg`, `RandomPkg`, `ScoreboardPkg`, `CovModelPkg`, `CovFsmPkg`, `CovExprPkg` |
| **Lint/Assertion**    | VHDL assertion package, generic TLM port width/direction checks |
| **STA/CDC**           | PrimeTime, VC-Verif, or simulator-based timing checks for critical paths |
| **Regression**        | Make/Jenkins + `test_runner` CLI sweep + coverage aggregation scripts |

---

## 8. Risks & Mitigation (OSVVM-Specific)
| **Risk**                                      | **Impact** | **Mitigation Strategy**                          |
|-----------------------------------------------|------------|--------------------------------------------------|
| Generic TLM port binding mismatches           | High       | Compile-time generic width/direction checks, `assert` on port misalignment during TB init |
| VHDL randomization precision limits           | Medium     | Use `RandomPkg` with explicit seed control, fallback to deterministic sequences for critical timing boundaries |
| Coverage model initialization delays          | Low/Med    | Explicit `CovModel.init_*()` calls in testbench setup phase, coverage reset hooks in `TestRunner` |
| Serial sampling alignment across clock domains| High       | Dedicated synchronization mailboxes, edge-triggered `wait` processes, SVA/VHDL assertion for setup/hold margins |
| Modulation equation verification complexity   | Medium     | Truth-table driven sequence generator, expression coverage on all 8 input combos, assertion on waveform equality |

---

## Appendix A: Requirement Traceability Summary (OSVVM Verification Mapping)

| **REQ Block** | **# of REQS** | **Traceability Status** | **OSVVM Verification Focus** |
|---------------|---------------|-------------------------|------------------------------|
| CPU Interface & Regs | 15 | ✅ Fully Traceable | Decode FSM coverage, Scoreboard D0–D7 alignment, generic R/W sequences |
| Port A / B / C | 29 | ✅ Fully Traceable | State coverage for direction/H-Z/latching, PΦ clocked sequences |
| Interrupt Controller | 9  | ✅ Fully Traceable | Expression coverage on MSK matrix, edge injection mailboxes, INT assertion timing |
| Clock & Divider | 14 | ✅ Fully Traceable | Ratio expression cov, source switch FSM, G4 enable glitch checks |
| WAIT Controller | 14 | ✅ Fully Traceable | Combinatorial wait detection assertions, tP/tA FSM coverage, DME propagation checks |
| Serial RX / TX | 20 | ✅ Fully Traceable | Frame structure FSM, CL1/CL0 sampling alignment, RD/TD flag lifecycle cov |
| Cassette Modulation | 6  | ✅ Fully Traceable | Equation assertion, F6 toggle FSM, FX/FY code expression coverage |
| Reset & Interface | 15 | ✅ Fully Traceable | Power-on reset sequences, pin state coverage, divider retention checks |
| Register Map / Decode | 20 | ✅ Fully Traceable | R/W permission assertions, full decode table sweep, illegal access rejection cov |

**Total Requirements:** `~142` | **Methodology:** OSVVM (TLM + CovModel + TestRunner + RandomPkg) | **Plan Status:** Ready for VHDL/OSVVM Implementation

---
*End of Verification Plan*  
🔹 *Next Steps: OSVVM package setup → Generic Driver/Monitor binding → CovModel instantiation → SequenceLibrary population → TestRunner regression sweep.*