-------------------------------------------------------------------------------
-- TC_LH5810_S06 : suite section 6, Clock source & divider (phase 5).
--
-- Test cases TC-LH5810-600 to TC-LH5810-610.
--
-- Observable: the CL0 pin, counted by the pin VC (Q_CL0_TOGGLES). The
-- divider output is serial_clk, which toggles every 2^k PHI_OS cycles for
-- ratio 2^(k+1). Over a window of W PHI_OS cycles the number of CL0
-- transitions is 2W/d for divide-by-d (divide-by-1 drives CL0 = PHI_OS, so
-- 2W). With W = 8d the expected count is 16, and each count is accepted
-- within +/-1 for the window start.
--
-- G register: G4 (bit 4) enables the CL0 output, G3 (bit 3) selects the
-- source (0 = internal PHI_OS, 1 = external CL0), G2:G0 the ratio.
--
-- Limits of this section:
--   * 600: the external CL0 source (CTRL_CL0_EN / CTRL_CL0_HALF, vcLH5810Pins)
--     is used. With G3=1 the pin shows only the external edges, so the DUT
--     does not add its own. That the controller clock follows CL0 internally
--     is not visible on a pin; it is only observable through serial frames and
--     is checked in phase 6.
--   * 610: after the divider reset, the first CL0 toggle comes 64 PHI_OS
--     cycles later (half period of divide-by-128), +/-2.
-------------------------------------------------------------------------------
architecture TC_LH5810_S06 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  -------------------------------------------------------------------------
  -- Control: report and stop
  -------------------------------------------------------------------------
  ControlProc : process
  begin
    SetTestName("S06_Clock_Source_Divider");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  -------------------------------------------------------------------------
  -- Test sequence
  -------------------------------------------------------------------------
  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- Count CL0 transitions over the next 'cycles' PHI_OS cycles.
  -------------------------------------------------------------------------
  procedure count_CL0(
    constant cycles : in  integer;
    variable   n    : out integer
  ) is
  begin
    PinControl(PinsRec, CTRL_CLEAR, 0);
    WaitForClock(CPURec, cycles);
    QueryCount(PinsRec, Q_CL0_TOGGLES, n);
  end procedure count_CL0;

  -------------------------------------------------------------------------
  -- Select a ratio with CL0 enabled (G4=1, G3=0), count CL0 over W = 8d
  -- cycles and expect 16 transitions (2W/d). Then restore G = 0.
  -------------------------------------------------------------------------
  procedure test_ratio(
    constant id   : in AlertLogIDType;
    constant code : in std_logic_vector(2 downto 0);
    constant d    : in integer;
    constant msg  : in string
  ) is
    variable n : integer;
  begin
    Write(CPURec, RS_G_REG, x"10" or ("00000" & code));
    WaitForClock(CPURec, 2);
    count_CL0(8 * d, n);
    AffirmIf(id, abs(n - 16) <= 1,
             msg & " CL0 transitions in 8d cycles: " & integer'image(n) & " (expected 16)");
    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 2);
  end procedure test_ratio;

  -------------------------------------------------------------------------
  -- TC-LH5810-600: Clock source selection (REQ-0501, 0503, 0504)
  -- G3=0: CL0 follows PHI_OS (divide-by-1), 16 transitions in 8 cycles.
  -- G3=1 with the external source off: DUT releases CL0, no transitions.
  -- G3=1 with the external source on (half period 20 ns, 160 ns window):
  -- 8 transitions, all from the source (the DUT adds none). The external
  -- source has period 40 ns against 10 ns for PHI_OS, so the two are told
  -- apart by count.
  -------------------------------------------------------------------------
  procedure test_600(id : AlertLogIDType) is
    variable n : integer;
  begin
    PinControl(PinsRec, CTRL_CL0_EN, 0);

    Write(CPURec, RS_G_REG, x"10");     -- G4=1, G3=0, divide-by-1
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIf(id, abs(n - 16) <= 1,
             "TC-LH5810-600 G3=0 CL0 follows PHI_OS: " & integer'image(n) & " transitions (expected 16)");

    Write(CPURec, RS_G_REG, x"18");     -- G4=1, G3=1, divide-by-1
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIfEqual(id, n, 0,
                  "TC-LH5810-600 G3=1 DUT releases CL0 (no source driven)");

    PinControl(PinsRec, CTRL_CL0_HALF, 20);
    PinControl(PinsRec, CTRL_CL0_EN, 1);
    WaitForClock(CPURec, 2);
    count_CL0(16, n);                   -- 160 ns = 8 half periods of the source
    AffirmIf(id, abs(n - 8) <= 1,
             "TC-LH5810-600 G3=1 CL0 follows the external source: " & integer'image(n) & " transitions (expected 8)");
    PinControl(PinsRec, CTRL_CL0_EN, 0);

    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 2);
  end procedure test_600;

  -------------------------------------------------------------------------
  -- TC-LH5810-609: Clock output enable (REQ-0513, 0514)
  -- G4=0 disables CL0; G4=1 with G3=0 enables it; G4=1 with G3=1 does not
  -- drive CL0 either.
  -------------------------------------------------------------------------
  procedure test_609(id : AlertLogIDType) is
    variable n : integer;
  begin
    Write(CPURec, RS_G_REG, x"00");     -- G4=0, G3=0
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIfEqual(id, n, 0, "TC-LH5810-609 G4=0 disables CL0 output (G3=0)");

    Write(CPURec, RS_G_REG, x"08");     -- G4=0, G3=1
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIfEqual(id, n, 0, "TC-LH5810-609 G4=0 disables CL0 output (G3=1)");

    Write(CPURec, RS_G_REG, x"10");     -- G4=1, G3=0
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIf(id, abs(n - 16) <= 1,
             "TC-LH5810-609 G4=1 G3=0 enables internal CL0 output: " & integer'image(n) & " transitions");

    Write(CPURec, RS_G_REG, x"18");     -- G4=1, G3=1
    WaitForClock(CPURec, 2);
    count_CL0(8, n);
    AffirmIfEqual(id, n, 0, "TC-LH5810-609 G4=1 G3=1 does not drive CL0 (external source)");

    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 2);
  end procedure test_609;

  -------------------------------------------------------------------------
  -- TC-LH5810-610: Divider reset operation (REQ-1313)
  -- Run divide-by-128 with CL0 enabled, then issue RS=0100 with R/W=0.
  -- G must read back unchanged (the reset affects only the divider), and
  -- the first CL0 transition comes 64 cycles after the reset, +/-2.
  -------------------------------------------------------------------------
  procedure test_610(id : AlertLogIDType) is
    variable r    : std_logic_vector(7 downto 0);
    variable n    : integer;
    variable cyc  : integer;
  begin
    Write(CPURec, RS_G_REG, x"12");     -- G4=1, G3=0, divide-by-128
    WaitForClock(CPURec, 37);           -- run the divider to an arbitrary phase

    Write(CPURec, RS_RESET_DIV, x"00"); -- divider reset command

    Read(CPURec, RS_G_REG, r);
    AffirmIfEqual(id, r, x"12", "TC-LH5810-610 G unchanged by divider reset");

    PinControl(PinsRec, CTRL_CLEAR, 0);
    cyc := 0;
    n   := 0;
    for i in 1 to 200 loop
      WaitForClock(CPURec, 1);
      cyc := cyc + 1;
      QueryCount(PinsRec, Q_CL0_TOGGLES, n);
      exit when n > 0;
    end loop;
    AffirmIf(id, (n > 0) and (abs(cyc - 64) <= 2),
             "TC-LH5810-610 first CL0 transition after divider reset at " &
             integer'image(cyc) & " cycles (expected 64)");

    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 2);
  end procedure test_610;

  begin
    RV.InitSeed("S06");
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");

    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-600"); test_600(id);
    id := NewID("TC-LH5810-601"); test_ratio(id, "000", 1,    "TC-LH5810-601 Phi/1:");
    id := NewID("TC-LH5810-602"); test_ratio(id, "001", 2,    "TC-LH5810-602 Phi/2:");
    id := NewID("TC-LH5810-603"); test_ratio(id, "010", 128,  "TC-LH5810-603 Phi/128:");
    id := NewID("TC-LH5810-604"); test_ratio(id, "011", 256,  "TC-LH5810-604 Phi/256:");
    id := NewID("TC-LH5810-605"); test_ratio(id, "100", 512,  "TC-LH5810-605 Phi/512:");
    id := NewID("TC-LH5810-606"); test_ratio(id, "101", 1024, "TC-LH5810-606 Phi/1024:");
    id := NewID("TC-LH5810-607"); test_ratio(id, "110", 2048, "TC-LH5810-607 Phi/2048:");
    id := NewID("TC-LH5810-608"); test_ratio(id, "111", 4096, "TC-LH5810-608 Phi/4096:");
    id := NewID("TC-LH5810-609"); test_609(id);
    id := NewID("TC-LH5810-610"); test_610(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S06;
