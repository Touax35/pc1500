-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S11 : suite section 11, reset and initial states.
--
-- Test cases TC-LH5810-1100 to TC-LH5810-1112, and the coverage case
-- TC-LH5810-1508 (reset states). The reset comes from the pin
-- VC (CTRL_RESET) and is applied in the background, so the pins can be
-- checked while RESET is held and again after it is released. Expected
-- states follow lh5810.pdf p.77 (table 3-4-4): registers 0 and ports in
-- input mode, D0-D7 / PA / PB high impedance, PC / INT / CL0 low, SD0 high,
-- and the divider not reset (REQ-LH5810-1012). INT, CL0 and SD0 take their
-- reset levels while RESET is held (TC-1108 to 1110).
--
-- TC-1112 is informational (the behaviour for a reset shorter than three
-- cycles is not defined), so it logs and makes no assertion.
-------------------------------------------------------------------------------
architecture TC_LH5810_S11 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S11_Reset_and_Initial_States");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- Time from now to the next CL0 transition between 0 and 1, read on the
  -- CL0Obs port. A change to or from 'Z' (the output being enabled or
  -- disabled by G4) is not a transition of the divider and is skipped.
  -- ok is false when no transition comes within 2 us.
  -------------------------------------------------------------------------
  procedure measure_next_toggle(
    variable dt : out time;
    variable ok : out boolean
  ) is
    variable t0, t_end : time;
    variable prev, v   : std_logic;
  begin
    t0    := now;
    t_end := now + 2 us;
    prev  := to_x01(CL0Obs);
    ok    := false;
    dt    := 0 ns;
    loop
      wait on CL0Obs for t_end - now;
      exit when now >= t_end;
      v := to_x01(CL0Obs);
      if (prev = '0' and v = '1') or (prev = '1' and v = '0') then
        ok := true;
        dt := now - t0;
        exit;
      end if;
      prev := v;
    end loop;
  end procedure measure_next_toggle;

  -------------------------------------------------------------------------
  -- TC-LH5810-1100 : RESET held for exactly 3, 4 and 8 cycles resets the
  -- chip. DDA, DDB and OPC, preloaded non-zero, read back 00.
  -- References REQ-LH5810-1002 to 1004; REQ-LH5810-1001 (three-cycle
  -- condition) is obsolete since 2026-11-18.
  -------------------------------------------------------------------------
  procedure test_1100(id : AlertLogIDType) is
    variable cycles : integer;
    variable r      : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 2 loop
      case n is
        when 0      => cycles := 3;
        when 1      => cycles := 4;
        when others => cycles := 8;
      end case;
      Write(CPURec, RS_DDA_REG, x"FF");
      Write(CPURec, RS_DDB_REG, x"FF");
      Write(CPURec, RS_OPC_REG, x"A5");

      PinControl(PinsRec, CTRL_RESET, cycles);
      WaitForClock(CPURec, cycles + 3);

      Read(CPURec, RS_DDA_REG, r);
      AffirmIfEqual(id, r, x"00", "TC-LH5810-1100 DDA cleared by a reset of " & integer'image(cycles) & " cycles");
      Read(CPURec, RS_DDB_REG, r);
      AffirmIfEqual(id, r, x"00", "TC-LH5810-1100 DDB cleared by a reset of " & integer'image(cycles) & " cycles");
      Read(CPURec, RS_OPC_REG, r);
      AffirmIfEqual(id, r, x"00", "TC-LH5810-1100 OPC cleared by a reset of " & integer'image(cycles) & " cycles");
    end loop;
  end procedure test_1100;

  -------------------------------------------------------------------------
  -- TC-LH5810-1101 : every applicable register reads 0 after reset. The
  -- divider is excepted (TC-1111). OPA and OPB have no direct read (a read
  -- returns the pins), so their reset value is seen on the pins after DDA
  -- and DDB are set to FF.
  -------------------------------------------------------------------------
  procedure test_1101(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
  begin
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_G_REG, x"A5");
    Write(CPURec, RS_MSK_REG, x"0F");
    Write(CPURec, RS_IF_REG, x"03");
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPA_REG, x"C3");
    Write(CPURec, RS_OPB_REG, x"3C");
    Write(CPURec, RS_OPC_REG, x"3C");

    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 6);

    Read(CPURec, RS_G_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1101 G cleared");
    Read(CPURec, RS_MSK_REG, r);
    AffirmIfEqual(id, r(3 downto 0), x"0", "TC-LH5810-1101 MSK cleared");
    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(3 downto 0), x"0", "TC-LH5810-1101 IF cleared");
    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1101 DDA cleared");
    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1101 DDB cleared");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1101 OPC cleared");

    -- OPA and OPB: with DDA=FF and DDB=FF the pins show the register value
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_DDB_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PA, x"00", "TC-LH5810-1101 OPA cleared (seen on PA)");
    PinCheck(id, PinsRec, PIN_PB, x"00", "TC-LH5810-1101 OPB cleared (seen on PB)");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_1101;

  -------------------------------------------------------------------------
  -- TC-LH5810-1102 / 1103 : PA and PB are inputs after reset.
  -------------------------------------------------------------------------
  procedure test_1102(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDA_REG, x"FF");
    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 6);
    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1102 all PA bits are inputs after reset");
  end procedure test_1102;

  procedure test_1103(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDB_REG, x"FF");
    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 6);
    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1103 all PB bits are inputs after reset");
  end procedure test_1103;

  -------------------------------------------------------------------------
  -- TC-LH5810-1104 : D0-D7 high impedance during and after reset, with no
  -- read cycle active.
  -------------------------------------------------------------------------
  procedure test_1104(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_D, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1104 D0-D7 high impedance during reset");
    WaitForClock(CPURec, 8);
    PinGet(PinsRec, PIN_D, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1104 D0-D7 high impedance after reset");
  end procedure test_1104;

  -------------------------------------------------------------------------
  -- TC-LH5810-1105 / 1106 : PA and PB high impedance. The pin level is
  -- Z only if no external driver is present, so PA_PULL / PB_PULL are Z.
  -- The ports are outputs with a value before the reset.
  -------------------------------------------------------------------------
  procedure test_1105(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_OPA_REG, x"A5");
    Write(CPURec, RS_DDA_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PA, x"A5", "TC-LH5810-1105 PA driven before the reset");

    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_PA, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1105 PA high impedance during reset");
    WaitForClock(CPURec, 8);
    PinGet(PinsRec, PIN_PA, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1105 PA high impedance after reset");
  end procedure test_1105;

  procedure test_1106(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_OPB_REG, x"3C");
    Write(CPURec, RS_DDB_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"3C", "TC-LH5810-1106 PB driven before the reset");

    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_PB, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1106 PB high impedance during reset");
    WaitForClock(CPURec, 8);
    PinGet(PinsRec, PIN_PB, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-1106 PB high impedance after reset");
  end procedure test_1106;

  -------------------------------------------------------------------------
  -- TC-LH5810-1107 : PC0-PC7 low during and after reset (OPC is FF before).
  -------------------------------------------------------------------------
  procedure test_1107(id : AlertLogIDType) is
  begin
    Write(CPURec, RS_OPC_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PC, x"FF", "TC-LH5810-1107 PC is FF before the reset");

    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinCheck(id, PinsRec, PIN_PC, x"00", "TC-LH5810-1107 PC low during reset");
    WaitForClock(CPURec, 8);
    PinCheck(id, PinsRec, PIN_PC, x"00", "TC-LH5810-1107 PC low after reset");
  end procedure test_1107;

  -------------------------------------------------------------------------
  -- TC-LH5810-1108 : INT low while RESET is held, with no interrupt source
  -- active.
  -------------------------------------------------------------------------
  procedure test_1108(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");
    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, got(0), '0', "TC-LH5810-1108 INT low during reset");
  end procedure test_1108;

  -------------------------------------------------------------------------
  -- TC-LH5810-1109 : SD0 high while RESET is held.
  -------------------------------------------------------------------------
  procedure test_1109(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_SD0, got);
    AffirmIfEqual(id, got(0), '1', "TC-LH5810-1109 SD0 high during reset");
  end procedure test_1109;

  -------------------------------------------------------------------------
  -- TC-LH5810-1110 : CL0 low while RESET is held. G is written first, so
  -- the low level comes from the reset and not from the output being
  -- disabled by G4=0.
  -------------------------------------------------------------------------
  procedure test_1110(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_G_REG, x"A5");
    WaitForClock(CPURec, 2);

    PinControl(PinsRec, CTRL_RESET, 6);
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_CL0, got);
    AffirmIfEqual(id, got(0), '0', "TC-LH5810-1110 CL0 low during reset");
  end procedure test_1110;

  -------------------------------------------------------------------------
  -- TC-LH5810-1111 : reset does not clear the divider. The divider is
  -- cleared by a write to RS=0100 and then runs for 30 cycles of the
  -- 64-cycle half period. A 3-cycle reset then follows.
  --   Retained: the next CL0 edge comes about 30 cycles after the reset.
  --   Cleared : it comes 64 cycles after the reset.
  -- The check is dt < 500 ns (50 cycles) from the call.
  -------------------------------------------------------------------------
  procedure test_1111(id : AlertLogIDType) is
    variable dt : time;
    variable ok : boolean;
  begin
    Write(CPURec, RS_G_REG, x"12");          -- divide by 128, CL0 enabled
    Write(CPURec, RS_RESET_DIV, x"00");      -- divider cleared here
    WaitForClock(CPURec, 30);

    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 5);

    -- The reset clears G, which turns the CL0 output off (G4=0). Write G again
    -- to enable it. This write does not touch the divider.
    Write(CPURec, RS_G_REG, x"12");
    measure_next_toggle(dt, ok);
    Log(id, "TC-LH5810-1111 next CL0 edge after the reset: " & to_string(dt), ALWAYS);
    AffirmIf(id, ok, "TC-LH5810-1111 CL0 toggles after the reset");
    AffirmIf(id, dt < 500 ns,
             "TC-LH5810-1111 divider keeps its state through the reset (next CL0 edge within 50 cycles): " &
             to_string(dt));

    Write(CPURec, RS_G_REG, x"00");
  end procedure test_1111;

  -------------------------------------------------------------------------
  -- TC-LH5810-1112 : RESET for 1 and 2 cycles. Not defined by the
  -- requirements, so this runs and logs only. No assertion.
  -------------------------------------------------------------------------
  procedure test_1112 is
  begin
    for cycles in 1 to 2 loop
      PinControl(PinsRec, CTRL_RESET, cycles);
      WaitForClock(CPURec, 4);
      Log("TC-LH5810-1112 RESET of " & integer'image(cycles) &
          " cycle(s) run; behaviour is not defined (informational)", INFO);
    end loop;
  end procedure test_1112;


  -------------------------------------------------------------------------
  -- TC-LH5810-1508 (COV-009) : reset states from several programmed
  -- configurations (lh5810.pdf p.77). Configurations:
  --   0 all zero          1 ports as outputs (DDA=DDB=FF, OPA/OPB/OPC set)
  --   2 IRQ interrupt pending (MSK0=1, INT asserted)
  --   3 CL0 output running (G=10, Φ/1)
  --   4 modulated transmission in progress (G=17, F6=1, L written)
  --   5 random values in all registers
  --   6 divider part-way through a count (divider retained, as TC-1111)
  -- While RESET is held: D, PA, PB high impedance; PC 00; INT, CL0 low;
  -- SD0 high. After the release: G, MSK, IF, DDA, DDB, OPC and F read 0.
  -- Models: configuration x pin (7 x 7 bins), and one bin for the
  -- divider. A bin is covered only when its check passed.
  -------------------------------------------------------------------------
  procedure test_1508(id : AlertLogIDType) is
    variable CovPin, CovDiv : CoverageIDType;
    variable got, r, v : std_logic_vector(7 downto 0);
    variable ok, regs_ok : boolean;
    variable dt : time;
    type exp_t is array (0 to 6) of std_logic_vector(7 downto 0);
    constant PINS : integer_vector(0 to 6) := (PIN_D, PIN_PA, PIN_PB, PIN_PC, PIN_INT, PIN_SD0, PIN_CL0);
    constant EXPV : exp_t := ("ZZZZZZZZ", "ZZZZZZZZ", "ZZZZZZZZ", x"00", x"00", x"01", x"00");
    constant NAMES : string(1 to 7) := "DABCISL";   -- D PA PB PC INT SD0 CL0
  begin
    CovPin := NewID("TC-LH5810-1508 configuration x pin");
    AddCross(CovPin, GenBin(0, 6), GenBin(0, 6));
    CovDiv := NewID("TC-LH5810-1508 divider retained");
    AddBins(CovDiv, GenBin(0, 0));
    for cfg in 0 to 6 loop
      case cfg is
        when 1 =>
          Write(CPURec, RS_DDA_REG, x"FF"); Write(CPURec, RS_DDB_REG, x"FF");
          Write(CPURec, RS_OPA_REG, x"A5"); Write(CPURec, RS_OPB_REG, x"5A");
          Write(CPURec, RS_OPC_REG, x"FF");
        when 2 =>
          Write(CPURec, RS_MSK_REG, x"01");
          PinDrive(PinsRec, DRV_IRQ, x"00");
          WaitForClock(CPURec, 2);
          PinDrive(PinsRec, DRV_IRQ, x"01");
          WaitForClock(CPURec, 2);
        when 3 =>
          Write(CPURec, RS_G_REG, x"10");
        when 4 =>
          Write(CPURec, RS_G_REG, x"17");
          Write(CPURec, RS_F_REG, x"41");
          Write(CPURec, RS_L_REG, x"5A");
          WaitForClock(CPURec, 200);
        when 5 =>
          Write(CPURec, RS_G_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_MSK_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_DDA_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_DDB_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_OPA_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_OPB_REG, RV.RandSlv(0, 255, 8));
          Write(CPURec, RS_OPC_REG, RV.RandSlv(1, 255, 8));
          Write(CPURec, RS_F_REG, RV.RandSlv(0, 255, 8));
        when 6 =>
          Write(CPURec, RS_G_REG, x"12");          -- divide by 128, CL0 enabled
          Write(CPURec, RS_RESET_DIV, x"00");      -- divider cleared here
          WaitForClock(CPURec, 30);
        when others =>
          null;
      end case;
      WaitForClock(CPURec, 2);

      -- Reset of 6 cycles, applied in the background; check while it is held
      PinControl(PinsRec, CTRL_RESET, 6);
      WaitForClock(CPURec, 2);
      for k in 0 to 6 loop
        PinGet(PinsRec, PINS(k), got);
        if k <= 2 then
          ok := got = EXPV(k);
        else
          ok := to_x01(got(0)) = EXPV(k)(0) and (k /= 3 or to_x01(got) = EXPV(k));
        end if;
        AffirmIf(id, ok, "TC-LH5810-1508 configuration " & integer'image(cfg) & ", pin " &
                 NAMES(k + 1) & " (D PA PB PC INT SD0 CL0) during reset: " & to_string(got));
        if ok then
          ICover(CovPin, (cfg, k));
        end if;
      end loop;
      WaitForClock(CPURec, 6);

      -- Registers after the release
      regs_ok := true;
      Read(CPURec, RS_G_REG, r);   regs_ok := regs_ok and r = x"00";
      Read(CPURec, RS_MSK_REG, r); regs_ok := regs_ok and r(3 downto 0) = x"0";
      Read(CPURec, RS_IF_REG, r);  regs_ok := regs_ok and r(1 downto 0) = "00";
      Read(CPURec, RS_DDA_REG, r); regs_ok := regs_ok and r = x"00";
      Read(CPURec, RS_DDB_REG, r); regs_ok := regs_ok and r = x"00";
      Read(CPURec, RS_OPC_REG, r); regs_ok := regs_ok and r = x"00";
      Read(CPURec, RS_F_REG, r);   regs_ok := regs_ok and r(6 downto 0) = "0000000";
      AffirmIf(id, regs_ok, "TC-LH5810-1508 configuration " & integer'image(cfg) &
               ": registers read 0 after the reset");

      if cfg = 6 then
        -- Divider retention, measured straight after a short reset: the
        -- divider is cleared, runs 30 of the 64 cycles of a half period,
        -- then a 3-cycle reset. Kept: the next CL0 edge comes about 25
        -- cycles after the G write. Cleared: about 60.
        Write(CPURec, RS_G_REG, x"12");
        Write(CPURec, RS_RESET_DIV, x"00");
        WaitForClock(CPURec, 30);
        PinControl(PinsRec, CTRL_RESET, 3);
        WaitForClock(CPURec, 5);
        Write(CPURec, RS_G_REG, x"12");
        measure_next_toggle(dt, ok);
        ok := ok and dt < 500 ns;
        AffirmIf(id, ok, "TC-LH5810-1508 divider kept through the reset: next CL0 edge after " &
                 to_string(dt));
        if ok then
          ICover(CovDiv, 0);
        end if;
        Write(CPURec, RS_G_REG, x"00");
      end if;
      PinDrive(PinsRec, DRV_IRQ, x"00");
      Read(CPURec, RS_U_READ, r);
      WaitForClock(CPURec, 2);
    end loop;
    AffirmIf(id, IsCovered(CovPin), "TC-LH5810-1508 configuration x pin coverage " &
             to_string(GetCov(CovPin), 1) & "%");
    AffirmIf(id, IsCovered(CovDiv), "TC-LH5810-1508 divider retention covered");
  end procedure test_1508;
  begin
    RV.InitSeed(seed_name("S11", SEED));
    Log("Random seed: " & seed_name("S11", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-1100"); test_1100(id);
    id := NewID("TC-LH5810-1101"); test_1101(id);
    id := NewID("TC-LH5810-1102"); test_1102(id);
    id := NewID("TC-LH5810-1103"); test_1103(id);
    id := NewID("TC-LH5810-1104"); test_1104(id);
    id := NewID("TC-LH5810-1105"); test_1105(id);
    id := NewID("TC-LH5810-1106"); test_1106(id);
    id := NewID("TC-LH5810-1107"); test_1107(id);
    id := NewID("TC-LH5810-1108"); test_1108(id);
    id := NewID("TC-LH5810-1109"); test_1109(id);
    id := NewID("TC-LH5810-1110"); test_1110(id);
    id := NewID("TC-LH5810-1111"); test_1111(id);
    id := NewID("TC-LH5810-1508"); test_1508(id);
    test_1112;

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S11;
