-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S13 : suite section 13, functional register map.
--
-- Test cases TC-LH5810-1300 to TC-LH5810-1307. TC-LH5810-1300 observes F by
-- readback (lh5810.pdf p.72: F is read/write at RS=0111). The coverage
-- case TC-LH5810-1501 (port directions) also runs here.
-------------------------------------------------------------------------------
architecture TC_LH5810_S13 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S13_Functional_Register_Map");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -- TC-LH5810-1300 : F is writable by the CPU (REQ-LH5810-1201). Walking one
  -- and walking zero over F6:F0 isolate each bit, then every F6:F0 code is
  -- written with a random D7. Bit 7 is "X" in lh5810.pdf p.72, so it is not
  -- checked.
  procedure test_1300(id : AlertLogIDType) is
    variable w, r : std_logic_vector(7 downto 0);
  begin
    for i in 0 to 6 loop
      w := std_logic_vector(to_unsigned(2**i, 8));
      Write(CPURec, RS_F_REG, w);
      Read(CPURec, RS_F_REG, r);
      AffirmIfEqual(id, r(6 downto 0), w(6 downto 0), "TC-LH5810-1300 F walking one");
      w := not w;
      Write(CPURec, RS_F_REG, w);
      Read(CPURec, RS_F_REG, r);
      AffirmIfEqual(id, r(6 downto 0), w(6 downto 0), "TC-LH5810-1300 F walking zero");
    end loop;
    for n in 0 to 127 loop
      w := RV.RandSlv(0, 1, 1) & std_logic_vector(to_unsigned(n, 7));
      Write(CPURec, RS_F_REG, w);
      Read(CPURec, RS_F_REG, r);
      AffirmIfEqual(id, r(6 downto 0), w(6 downto 0),
                    "TC-LH5810-1300 F6:F0 code, D=" & to_hxstring(w));
    end loop;
    Write(CPURec, RS_F_REG, x"00");
  end procedure test_1300;

  -- TC-LH5810-1301 : OPC readable and writable; PC pins follow OPC.
  procedure test_1301(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPC_REG, WriteData);
      Read(CPURec, RS_OPC_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1301 OPC readback");
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PC, WriteData, "TC-LH5810-1301 PC pins follow OPC");
    end loop;
    Write(CPURec, RS_OPC_REG, x"00");
  end procedure test_1301;

  -- TC-LH5810-1302 : G readable and writable.
  procedure test_1302(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_G_REG, WriteData);
      Read(CPURec, RS_G_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1302 G readback");
    end loop;
    Write(CPURec, RS_G_REG, x"00");
  end procedure test_1302;

  -- TC-LH5810-1303 : MSK3:0 take all 16 combinations.
  procedure test_1303(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
  begin
    for m in 0 to 15 loop
      Write(CPURec, RS_MSK_REG, std_logic_vector(to_unsigned(m, 8)));
      Read(CPURec, RS_MSK_REG, ReadData);
      AffirmIfEqual(id, ReadData(3 downto 0), std_logic_vector(to_unsigned(m, 4)),
                    "TC-LH5810-1303 MSK3:0 combination");
    end loop;
    Write(CPURec, RS_MSK_REG, x"00");
  end procedure test_1303;

  -- TC-LH5810-1304 : IF1:IF0 follow CPU writes. MSK is zero so that no
  -- interrupt flag is set by hardware while the test runs.
  procedure test_1304(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_MSK_REG, x"00");
    for m in 0 to 3 loop
      Write(CPURec, RS_IF_REG, std_logic_vector(to_unsigned(m, 8)));
      Read(CPURec, RS_IF_REG, ReadData);
      AffirmIfEqual(id, ReadData(1 downto 0), std_logic_vector(to_unsigned(m, 2)),
                    "TC-LH5810-1304 IF1:IF0 combination");
    end loop;
    Write(CPURec, RS_IF_REG, x"00");
  end procedure test_1304;

  -- TC-LH5810-1305 : OPA buffers PA in both directions.
  procedure test_1305(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
  begin
    -- Output mode: PA pins carry OPA
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_OPA_REG, x"C3");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PA, x"C3", "TC-LH5810-1305 output mode: PA follows OPA");

    -- Input mode: PA pins are read into the CPU, OPA is not driving them
    Write(CPURec, RS_DDA_REG, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, x"69");
    WaitForClock(CPURec, 1);
    Read(CPURec, RS_OPA_REG, ReadData);
    AffirmIfEqual(id, to_x01(ReadData), x"69", "TC-LH5810-1305 input mode: OPA read returns the PA pins");
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_1305;

  -- TC-LH5810-1306 : OPB buffers PB in both directions.
  procedure test_1306(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPB_REG, x"3C");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"3C", "TC-LH5810-1306 output mode: PB follows OPB");

    Write(CPURec, RS_DDB_REG, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, x"96");
    WaitForClock(CPURec, 1);
    Read(CPURec, RS_OPB_REG, ReadData);
    AffirmIfEqual(id, to_x01(ReadData), x"96", "TC-LH5810-1306 input mode: OPB read returns the PB pins");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_1306;

  -- TC-LH5810-1307 : each DDB bit controls its own PB pin. The PB pins are
  -- driven low by OPB=00 where DDB=1, and read high from the pull-up elsewhere.
  procedure test_1307(id : AlertLogIDType) is
    variable expected : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_OPB_REG, x"00");
    for i in 0 to 7 loop
      Write(CPURec, RS_DDB_REG, std_logic_vector(to_unsigned(2**i, 8)));
      expected := (others => '1');
      expected(i) := '0';
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PB, expected, "TC-LH5810-1307 only the DDB bit set drives its PB pin");
    end loop;
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_1307;

  -- TC-LH5810-1501 (COV-002) : port direction coverage for DDA and DDB.
  -- Patterns 00, FF, AA, 55, walking one, walking zero and 8 random masks
  -- per port. For each, random OPA/OPB data and random external pin values
  -- are applied and the pins are checked: an output bit carries the latch,
  -- an input bit the external value. Two models, sampled only when the
  -- check passed: port x bit x direction (32 bins) and port x pattern
  -- (2 x 20 representative patterns).
  procedure test_1501(id : AlertLogIDType) is
    variable CovBit, CovPat : CoverageIDType;
    variable dir, latch, ext, got, expv : std_logic_vector(7 downto 0);
    variable ok : boolean;
    variable rs_dir, rs_lat : std_logic_vector(16 downto 0);
    variable pin, pull : integer;
  begin
    CovBit := NewID("TC-LH5810-1501 port x bit x direction");
    AddCross(CovBit, GenBin(0, 1), GenBin(0, 7), GenBin(0, 1));
    CovPat := NewID("TC-LH5810-1501 port x pattern");
    AddCross(CovPat, GenBin(0, 1), GenBin(0, 19));
    for pt in 0 to 1 loop
      if pt = 0 then
        rs_dir := RS_DDA_REG; rs_lat := RS_OPA_REG; pin := PIN_PA; pull := DRV_PA_PULL;
      else
        rs_dir := RS_DDB_REG; rs_lat := RS_OPB_REG; pin := PIN_PB; pull := DRV_PB_PULL;
      end if;
      for n in 0 to 27 loop
        case n is
          when 0          => dir := x"00";
          when 1          => dir := x"FF";
          when 2          => dir := x"AA";
          when 3          => dir := x"55";
          when 4 to 11    => dir := (others => '0'); dir(n - 4) := '1';
          when 12 to 19   => dir := (others => '1'); dir(n - 12) := '0';
          when others     => dir := RV.RandSlv(0, 255, 8);
        end case;
        latch := RV.RandSlv(0, 255, 8);
        ext   := RV.RandSlv(0, 255, 8);
        Write(CPURec, rs_dir, dir);
        Write(CPURec, rs_lat, latch);
        PinDrive(PinsRec, pull, PullDrive(dir, ext));
        WaitForClock(CPURec, 1);
        PinGet(PinsRec, pin, got);
        expv := PortExpect(dir, latch, ext);
        ok := got = expv;
        AffirmIf(id, ok, "TC-LH5810-1501 port " & integer'image(pt) & " DD=" &
                 to_hxstring(dir) & " latch=" & to_hxstring(latch) & " ext=" &
                 to_hxstring(ext) & ": pins " & to_hxstring(got) & ", expected " & to_hxstring(expv));
        if ok then
          for i in 0 to 7 loop
            if dir(i) = '1' then
              ICover(CovBit, (pt, i, 1));
            else
              ICover(CovBit, (pt, i, 0));
            end if;
          end loop;
          if n <= 19 then
            ICover(CovPat, (pt, n));
          end if;
        end if;
      end loop;
      Write(CPURec, rs_dir, x"00");
      Write(CPURec, rs_lat, x"00");
      PinDrive(PinsRec, pull, "HHHHHHHH");
    end loop;
    AffirmIf(id, IsCovered(CovBit), "TC-LH5810-1501 every bit in both directions on both ports: " &
             to_string(GetCov(CovBit), 1) & "%");
    AffirmIf(id, IsCovered(CovPat), "TC-LH5810-1501 every representative pattern on both ports: " &
             to_string(GetCov(CovPat), 1) & "%");
  end procedure test_1501;
  begin
    RV.InitSeed(seed_name("S13", SEED));
    Log("Random seed: " & seed_name("S13", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-1300"); test_1300(id);
    id := NewID("TC-LH5810-1301"); test_1301(id);
    id := NewID("TC-LH5810-1302"); test_1302(id);
    id := NewID("TC-LH5810-1303"); test_1303(id);
    id := NewID("TC-LH5810-1304"); test_1304(id);
    id := NewID("TC-LH5810-1305"); test_1305(id);
    id := NewID("TC-LH5810-1306"); test_1306(id);
    id := NewID("TC-LH5810-1307"); test_1307(id);
    id := NewID("TC-LH5810-1501"); test_1501(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S13;
