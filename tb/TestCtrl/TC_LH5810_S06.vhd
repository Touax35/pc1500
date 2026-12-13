-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S06 : suite section 6, Clock source & divider (phase 5).
--
-- Test cases TC-LH5810-600 to TC-LH5810-610, and the coverage case
-- TC-LH5810-1505 (G3 x G2:G0, checked through transmitted frames).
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


  -------------------------------------------------------------------------
  -- TC-LH5810-1505 (COV-006) : clock source x divider coverage, G3 x G2:G0
  -- (16 bins). For each combination a frame is transmitted and decoded
  -- from SD0 alone: the start bit is the first SD0 fall after the L write,
  -- and cell k is sampled at its middle, (k + 0.5) cells later. The cell is
  -- d source periods (lh5810.pdf p.70: "Clock derived from ΦOS" for G3 = 0,
  -- "Clock derived from CL0" for G3 = 1; every rate set by G2:G0):
  --   G3 = 0: d x 10 ns (ΦOS); G3 = 1: d x 40 ns, from the external CL0
  --   source of the pin VC (half period 20 ns).
  -- The frame must be start, data LSB first, two stop bits, and TD must be
  -- set at the end. A bin is covered only when its frame passed.
  -------------------------------------------------------------------------
  procedure test_1505(id : AlertLogIDType) is
    type int_arr is array (0 to 7) of integer;
    constant DIV : int_arr := (1, 2, 128, 256, 512, 1024, 2048, 4096);
    variable Cov   : CoverageIDType;
    variable cell, t_s : time;
    variable b, r  : std_logic_vector(7 downto 0);
    variable cells : std_logic_vector(0 to 10);
    variable expf  : std_logic_vector(0 to 10);
    variable ok    : boolean;
    variable gv    : std_logic_vector(7 downto 0);
  begin
    Cov := NewID("TC-LH5810-1505 G3 x G2:G0");
    AddCross(Cov, GenBin(0, 1), GenBin(0, 7));
    PinControl(PinsRec, CTRL_CL0_HALF, 20);
    for g3 in 0 to 1 loop
      if g3 = 1 then
        PinControl(PinsRec, CTRL_CL0_EN, 1);
      else
        PinControl(PinsRec, CTRL_CL0_EN, 0);
      end if;
      for code in 0 to 7 loop
        if g3 = 1 then
          cell := DIV(code) * 40 ns;
        else
          cell := DIV(code) * 10 ns;
        end if;
        gv := "0000" & std_logic'val(std_logic'pos('0') + g3) & std_logic_vector(to_unsigned(code, 3));
        Write(CPURec, RS_G_REG, gv);
        WaitForClock(CPURec, 4);
        b := RV.RandSlv(1, 254, 8);
        expf(0) := '0';
        for i in 0 to 7 loop expf(i + 1) := b(i); end loop;
        expf(9) := '1'; expf(10) := '1';

        Write(CPURec, RS_L_REG, b);
        if SD0Obs /= '0' then
          wait until SD0Obs = '0' for 3 * cell + 1 us;
        end if;
        ok := SD0Obs = '0';
        t_s := now;
        cells := (others => 'X');
        if ok then
          for k in 0 to 10 loop
            wait for (t_s + k * cell + cell / 2) - now;
            cells(k) := SD0Obs;
          end loop;
          wait for (t_s + 11 * cell + cell / 2 + 100 ns) - now;
        end if;
        Read(CPURec, RS_IF_REG, r);
        ok := ok and cells = expf and r(3) = '1';
        AffirmIf(id, ok, "TC-LH5810-1505 G3=" & integer'image(g3) & " G2:G0=" & integer'image(code) &
                 " (cell " & to_string(cell) & "), data " & to_hxstring(b) & ": cells " &
                 to_string(cells) & ", expected " & to_string(expf) & ", TD = " & to_string(r(3)));
        if ok then
          ICover(Cov, (g3, code));
        end if;
      end loop;
    end loop;
    PinControl(PinsRec, CTRL_CL0_EN, 0);
    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 2);
    AffirmIf(id, IsCovered(Cov), "TC-LH5810-1505 G3 x G2:G0 coverage " & to_string(GetCov(Cov), 1) & "%");
  end procedure test_1505;
  begin
    RV.InitSeed(seed_name("S06", SEED));
    Log("Random seed: " & seed_name("S06", SEED), ALWAYS);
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
    id := NewID("TC-LH5810-1505"); test_1505(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S06;
