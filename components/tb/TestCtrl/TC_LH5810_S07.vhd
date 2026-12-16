-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S07 : suite section 7, WAIT controller and slow memory
-- interface (phase 9).
--
-- Test cases TC-LH5810-700 to TC-LH5810-713, and the coverage case
-- TC-LH5810-1506 (G7:G5 x ME channel).
--
-- Source: lh5810.pdf p.70 (G7:G5 table), p.75 (wait control), p.76 (wait
-- of the controller itself, DME timing) and p.84 (WAIT/DME waveforms).
--
-- Time unit (D10): t is one ΦOS period. The diagram on p.76 marks t across
-- one ΦOS cycle. The testbench ΦOS period is 10 ns.
--
-- Expected behaviour, from the diagrams:
--  * WAIT is active high (p.75, p.84). It rises as soon as
--    W0·ME0 + W1·ME1 = 1.
--  * Counting starts at the first ΦOS rising edge after the condition, R1.
--    tP runs from R1 to a ΦOS falling edge (1.5t or 2.5t); DME rises there.
--    tA runs from the end of tP to a ΦOS rising edge; WAIT is released
--    there, at R1 + (tP + tA).
--  * DME stays low during tP (precharge), then follows ME: it falls with ME.
--  * Without a wait condition, DME0 and DME1 follow ME0 and ME1.
--  * The CPU samples WAIT on ΦOS falling edges (p.84: tWS is set up to the
--    falling edge). A wait of tP + tA is therefore tP + tA falling edges
--    with WAIT high, and the controller's own wait is one.
--
-- ME and W are driven through MemDrv 1 ns after a ΦOS falling edge, as the
-- CPU does (p.84: tD after the falling edge). Checks are made 1 ns after a
-- change. The CPU bus VC ignores WAIT, except in TC-712 and 713, where it
-- holds each access while WAIT is high (OPT_HONOUR_WAIT).
-------------------------------------------------------------------------------
architecture TC_LH5810_S07 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  constant T_NS : integer := 10;        -- t = one ΦOS period
  constant T    : time    := T_NS * 1 ns;

  -- Falling edges of ΦOS with WAIT high, counted since the start
  signal WaitSamples : integer := 0;
  -- ΦOS edges (both) with DME0 high, counted since the start
  signal Dme0Edges   : integer := 0;

  -- tP and tA in half periods of t, indexed by G7:G5 (lh5810.pdf p.70)
  type half_t is array (0 to 7) of integer;
  constant TP_HALF : half_t := (5, 5, 5, 5, 3, 3, 3, 3);       -- 2.5t / 1.5t
  constant TA_HALF : half_t := (23, 13, 7, 5, 25, 15, 9, 7);   -- 11.5t ... 3.5t

begin

  ControlProc : process
  begin
    SetTestName("S07_Wait_Controller");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  -- WAIT as the CPU sees it: sampled on each ΦOS falling edge
  WaitMonitor : process
  begin
    wait until PhiObs = '0';
    if WaitObs = '1' then
      WaitSamples <= WaitSamples + 1;
    end if;
  end process WaitMonitor;

  -- DME1 sampled on both ΦOS edges, to compare its waveform between accesses
  -- (a register access of the controller is in ME1: the chip select includes ME1)
  Dme0Monitor : process
  begin
    wait on PhiObs;
    if DME1Obs = '1' then
      Dme0Edges <= Dme0Edges + 1;
    end if;
  end process Dme0Monitor;

  LH5810Proc : process
    variable id  : AlertLogIDType;
    variable Cov : CoverageIDType;
    -- DME0 high edges for a read and a write with W0 = W1 = 0 (TC-712),
    -- the reference for TC-713
    variable RefDmeRead, RefDmeWrite : integer := -1;

    procedure phi_fall is
    begin
      if PhiObs = '0' then
        wait until PhiObs = '1';
      end if;
      wait until PhiObs = '0';
    end procedure phi_fall;

    -- Drive W1 W0 ME1 ME0 1 ns after the next ΦOS falling edge, then let
    -- 1 ns pass so that the outputs can be checked.
    procedure drive_mem(constant v : in std_logic_vector(3 downto 0)) is
    begin
      phi_fall;
      wait for 1 ns;
      MemDrv <= v;
      wait for 1 ns;
    end procedure drive_mem;

    function set_wait(code : integer) return std_logic_vector is
    begin
      return std_logic_vector(to_unsigned(code, 3)) & "00000";
    end function set_wait;

    function half_str(h : integer) return string is
    begin
      return integer'image(h / 2) & "." & integer'image((h mod 2) * 5) & "t";
    end function half_str;

    -------------------------------------------------------------------------
    -- One external wait on channel ch (0: W0/ME0/DME0, 1: W1/ME1/DME1) with
    -- G7:G5 = code. Checks tP, tA, the number of WAIT samples, DME precharge
    -- and DME following ME, and that the other DME stays low.
    -------------------------------------------------------------------------
    procedure ext_wait(
      constant id   : in AlertLogIDType;
      constant ch   : in integer;
      constant code : in integer;
      constant name : in string
    ) is
      variable on_v           : std_logic_vector(3 downto 0);
      variable t_r1, t_dme, t_wf : time;
      variable c0, n          : integer;
      variable dme, other     : std_logic;
      variable tp, ta         : integer;   -- measured, half periods
      constant msg : string := name & " G7:G5=" & integer'image(code) & " ch" & integer'image(ch);
    begin
      Write(CPURec, RS_G_REG, set_wait(code));
      WaitForClock(CPURec, 2);
      if ch = 0 then on_v := "0101"; else on_v := "1010"; end if;

      c0 := WaitSamples;
      drive_mem(on_v);
      if ch = 0 then dme := DME0Obs; other := DME1Obs; else dme := DME1Obs; other := DME0Obs; end if;
      AffirmIfEqual(id, WaitObs, '1', msg & ": WAIT asserted with the wait condition");
      AffirmIfEqual(id, dme, '0', msg & ": DME low at the start of tP (precharge)");

      -- R1: first ΦOS rising edge after the condition
      wait until PhiObs = '1';
      t_r1 := now;

      -- End of tP: DME rises
      if ch = 0 then
        if DME0Obs /= '1' then wait until DME0Obs = '1' for 40 * T; end if;
        dme := DME0Obs;
      else
        if DME1Obs /= '1' then wait until DME1Obs = '1' for 40 * T; end if;
        dme := DME1Obs;
      end if;
      t_dme := now;
      AffirmIfEqual(id, dme, '1', msg & ": DME rises at the end of tP");
      AffirmIfEqual(id, WaitObs, '1', msg & ": WAIT still asserted at the end of tP");

      -- End of tA: WAIT released
      if WaitObs /= '0' then wait until WaitObs = '0' for 40 * T; end if;
      t_wf := now;
      AffirmIfEqual(id, WaitObs, '0', msg & ": WAIT released");

      tp := (t_dme - t_r1) / (T / 2);
      ta := (t_wf - t_dme) / (T / 2);
      AffirmIf(id, t_dme - t_r1 = TP_HALF(code) * T / 2,
               msg & ": tP = " & to_string(t_dme - t_r1) & ", expected " & half_str(TP_HALF(code)));
      AffirmIf(id, t_wf - t_dme = TA_HALF(code) * T / 2,
               msg & ": tA = " & to_string(t_wf - t_dme) & ", expected " & half_str(TA_HALF(code)));

      -- The CPU finishes its cycle a little later: WAIT stays released and
      -- DME stays high while ME is still active.
      phi_fall;
      phi_fall;
      wait for 1 ns;
      n := WaitSamples - c0;
      AffirmIfEqual(id, n, (TP_HALF(code) + TA_HALF(code)) / 2,
                    msg & ": WAIT samples seen by the CPU (tP + tA)");
      AffirmIfEqual(id, WaitObs, '0', msg & ": WAIT stays released while ME is active");
      if ch = 0 then dme := DME0Obs; other := DME1Obs; else dme := DME1Obs; other := DME0Obs; end if;
      AffirmIfEqual(id, dme, '1', msg & ": DME high until ME falls");
      AffirmIfEqual(id, other, '0', msg & ": the other DME stays low");

      -- End of the cycle: ME and W fall, DME follows ME
      MemDrv <= "0000";
      wait for 1 ns;
      if ch = 0 then dme := DME0Obs; else dme := DME1Obs; end if;
      AffirmIfEqual(id, dme, '0', msg & ": DME falls with ME");
      AffirmIfEqual(id, WaitObs, '0', msg & ": WAIT low after the cycle");
      WaitForClock(CPURec, 3);
    end procedure ext_wait;

    -------------------------------------------------------------------------
    -- TC-LH5810-700 : WAIT = W0·ME0 + W1·ME1 for all 16 input combinations
    -- (REQ-LH5810-0601). Each combination starts from all inputs low; WAIT
    -- is checked before the counter can release it.
    -------------------------------------------------------------------------
    procedure test_700(id : AlertLogIDType) is
      variable v   : std_logic_vector(3 downto 0);
      variable exp : std_logic;
    begin
      Cov := NewID("TC-LH5810-700 W1 W0 ME1 ME0");
      AddBins(Cov, GenBin(0, 15));
      Write(CPURec, RS_G_REG, set_wait(0));
      WaitForClock(CPURec, 2);
      for m in 0 to 15 loop
        v   := std_logic_vector(to_unsigned(m, 4));
        exp := (v(2) and v(0)) or (v(3) and v(1));
        drive_mem(v);
        AffirmIfEqual(id, WaitObs, exp,
                      "TC-LH5810-700 W1 W0 ME1 ME0 = " & to_string(v));
        ICover(Cov, m);
        drive_mem("0000");
        AffirmIfEqual(id, WaitObs, '0', "TC-LH5810-700 WAIT low with all inputs low");
        WaitForClock(CPURec, 2);
      end loop;
      AffirmIf(id, IsCovered(Cov), "TC-LH5810-700 all 16 input combinations exercised");
    end procedure test_700;

    -------------------------------------------------------------------------
    -- TC-LH5810-709 : with W0 = W1 = 0, DME0 and DME1 follow ME0 and ME1
    -- (REQ-LH5810-0611). ME changes after falling and after rising edges.
    -------------------------------------------------------------------------
    procedure test_709(id : AlertLogIDType) is
      variable v : std_logic_vector(3 downto 0);
    begin
      for k in 0 to 39 loop
        if k < 4 then
          v := "00" & std_logic_vector(to_unsigned(k, 2));
        else
          v := "00" & RV.RandSlv(0, 3, 2);
        end if;
        if k mod 2 = 0 then
          drive_mem(v);
        else
          wait until PhiObs = '1';
          wait for 1 ns;
          MemDrv <= v;
          wait for 1 ns;
        end if;
        AffirmIf(id, DME0Obs = v(0) and DME1Obs = v(1) and WaitObs = '0',
                 "TC-LH5810-709 ME1 ME0 = " & to_string(v(1 downto 0)) &
                 ": DME1 DME0 = " & to_string(DME1Obs) & to_string(DME0Obs) &
                 ", WAIT = " & to_string(WaitObs));
      end loop;
      drive_mem("0000");
      WaitForClock(CPURec, 2);
    end procedure test_709;

    -------------------------------------------------------------------------
    -- TC-LH5810-712 : an access to the controller itself, with W0 = W1 = 0,
    -- gives one WAIT sample (REQ-LH5810-0614). The CPU bus VC holds the
    -- access while WAIT is high (OPT_HONOUR_WAIT), as the LH5801 does, so a
    -- longer wait would show as more samples instead of being cut short by
    -- the end of the access.
    -- TC-LH5810-713 : the same with W0 or W1 active, and G7:G5 = 000 (which
    -- would give 14 samples for an external wait): still one sample. The
    -- controller's own wait replaces the W0/W1 wait completely (owner
    -- decision, specification open point 15), so DME1 (the access is in ME1)
    -- must have the same waveform as in TC-712: it follows ME1, with no precharge hold.
    -------------------------------------------------------------------------
    procedure self_access(
      constant id    : in  AlertLogIDType;
      constant name  : in  string;
      variable dme_r : out integer;
      variable dme_w : out integer
    ) is
      variable c0, d0 : integer;
      variable r      : std_logic_vector(7 downto 0);
    begin
      c0 := WaitSamples;
      d0 := Dme0Edges;
      Read(CPURec, RS_G_REG, r);
      WaitForClock(CPURec, 2);
      dme_r := Dme0Edges - d0;
      AffirmIfEqual(id, WaitSamples - c0, 1, name & ": WAIT samples for a register read");
      AffirmIfEqual(id, r, x"00", name & ": the read completes with the G value");
      c0 := WaitSamples;
      d0 := Dme0Edges;
      Write(CPURec, RS_OPC_REG, x"5A");
      WaitForClock(CPURec, 2);
      dme_w := Dme0Edges - d0;
      AffirmIfEqual(id, WaitSamples - c0, 1, name & ": WAIT samples for a register write");
      AffirmIfEqual(id, WaitObs, '0', name & ": WAIT low after the access");
      Read(CPURec, RS_OPC_REG, r);
      AffirmIfEqual(id, r, x"5A", name & ": the write completed");
      Write(CPURec, RS_OPC_REG, x"00");
    end procedure self_access;

    procedure test_712(id : AlertLogIDType) is
    begin
      SetModelOptions(CPURec, OPT_HONOUR_WAIT, true);
      Write(CPURec, RS_G_REG, x"00");
      WaitForClock(CPURec, 2);
      self_access(id, "TC-LH5810-712 W0=W1=0", RefDmeRead, RefDmeWrite);
      AffirmIf(id, RefDmeRead > 0 and RefDmeWrite > 0,
               "TC-LH5810-712 DME1 follows ME1 during the access: " &
               integer'image(RefDmeRead) & " and " & integer'image(RefDmeWrite) & " high edges");
    end procedure test_712;

    procedure test_713(id : AlertLogIDType) is
      variable dr, dw : integer;
    begin
      Write(CPURec, RS_G_REG, x"00");      -- G7:G5 = 000: 14 for an external wait
      WaitForClock(CPURec, 2);
      drive_mem("1000");                   -- W1 = 1, ME1 from the CPU access
      self_access(id, "TC-LH5810-713 W1=1", dr, dw);
      AffirmIf(id, dr = RefDmeRead and dw = RefDmeWrite,
               "TC-LH5810-713 W1=1: DME1 as without W1 (read " & integer'image(dr) & "/" &
               integer'image(RefDmeRead) & ", write " & integer'image(dw) & "/" &
               integer'image(RefDmeWrite) & " high edges)");
      drive_mem("1100");                   -- W0 = W1 = 1
      self_access(id, "TC-LH5810-713 W0=W1=1", dr, dw);
      AffirmIf(id, dr = RefDmeRead and dw = RefDmeWrite,
               "TC-LH5810-713 W0=W1=1: DME1 as without W1 (read " & integer'image(dr) & "/" &
               integer'image(RefDmeRead) & ", write " & integer'image(dw) & "/" &
               integer'image(RefDmeWrite) & " high edges)");
      drive_mem("0000");
      WaitForClock(CPURec, 2);
      SetModelOptions(CPURec, OPT_HONOUR_WAIT, false);
    end procedure test_713;


    -------------------------------------------------------------------------
    -- TC-LH5810-1506 (COV-007) : wait-state coverage, G7:G5 x ME channel
    -- (16 bins), in an order chosen by OSVVM intelligent coverage. Each
    -- point runs the full ext_wait check (tP, tA, WAIT samples, DME
    -- precharge and follow); a bin is covered only when that check raised
    -- no alert.
    -------------------------------------------------------------------------
    procedure test_1506(id : AlertLogIDType) is
      variable Cov : CoverageIDType;
      variable pt  : integer_vector(0 to 1);
      variable e0, n : integer;
    begin
      Cov := NewID("TC-LH5810-1506 G7:G5 x channel");
      AddCross(Cov, GenBin(0, 7), GenBin(0, 1));
      n := 0;
      while not IsCovered(Cov) and n < 40 loop
        n  := n + 1;
        pt := RandCovPoint(Cov);
        e0 := GetAlertCount(id);
        ext_wait(id, pt(1), pt(0), "TC-LH5810-1506");
        if GetAlertCount(id) = e0 then
          ICover(Cov, pt);
        end if;
      end loop;
      AffirmIf(id, IsCovered(Cov), "TC-LH5810-1506 G7:G5 x channel coverage " &
               to_string(GetCov(Cov), 1) & "%");
      Write(CPURec, RS_G_REG, x"00");
    end procedure test_1506;
  begin
    RV.InitSeed(seed_name("S07", SEED));
    Log("Random seed: " & seed_name("S07", SEED), ALWAYS);
    MemDrv <= "0000";
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-700"); test_700(id);
    for code in 0 to 7 loop
      id := NewID("TC-LH5810-" & integer'image(701 + code));
      ext_wait(id, 0, code, "TC-LH5810-" & integer'image(701 + code));
    end loop;
    id := NewID("TC-LH5810-709"); test_709(id);
    id := NewID("TC-LH5810-710");
    for code in 0 to 7 loop
      ext_wait(id, 0, code, "TC-LH5810-710 DME0");
    end loop;
    id := NewID("TC-LH5810-711");
    for code in 0 to 7 loop
      ext_wait(id, 1, code, "TC-LH5810-711 DME1");
    end loop;
    id := NewID("TC-LH5810-712"); test_712(id);
    id := NewID("TC-LH5810-713"); test_713(id);
    id := NewID("TC-LH5810-1506"); test_1506(id);

    Write(CPURec, RS_G_REG, x"00");
    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S07;
