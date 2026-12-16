-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S03 : suite section 3, Port B (PB0-PB7).
--
-- Test cases TC-LH5810-300, 301 and 304. TC-302 and 303 (PB7 interrupts)
-- move to phase 4 with the other interrupt tests. Same method as S02.
-------------------------------------------------------------------------------
architecture TC_LH5810_S03 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S03_Port_B");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- TC-LH5810-300 : each PB bit follows its own DDB bit. Direction patterns
  -- include 00, FF, AA, 55 and every one-hot value. OPB also stores the
  -- input data of a PB read (REQ-LH5810-0203).
  -------------------------------------------------------------------------
  procedure test_300(id : AlertLogIDType) is
    variable dir, latch, ext : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 11 loop
      case n is
        when 0      => dir := x"00";
        when 1      => dir := x"FF";
        when 2      => dir := x"AA";
        when 3      => dir := x"55";
        when others => dir := (others => '0'); dir(n - 4) := '1';
      end case;
      latch := RV.RandSlv(0, 255, 8);
      ext   := RV.RandSlv(0, 255, 8);
      CheckPort(id, CPURec, PinsRec, RS_DDB_REG, RS_OPB_REG, PIN_PB, DRV_PB_PULL,
                dir, latch, ext, "TC-LH5810-300 PB bit follows DDB");
    end loop;
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDB_REG, x"00");

    -- OPB stores input data (REQ-LH5810-0203): with DDB=00 a PB read
    -- returns the pins and loads them into OPB, as for OPA (lh5810.pdf
    -- p.72: OPB "has the same function as the OPA register"). Setting
    -- DDB=FF afterwards drives the captured value onto PB.
    Write(CPURec, RS_OPB_REG, x"00");
    for n in 0 to 3 loop
      ext := RV.RandSlv(1, 255, 8);
      Write(CPURec, RS_DDB_REG, x"00");
      PinDrive(PinsRec, DRV_PB_PULL, ext);
      WaitForClock(CPURec, 1);
      Read(CPURec, RS_OPB_REG, latch);
      AffirmIfEqual(id, to_x01(latch), ext, "TC-LH5810-300 PB read returns the PB pins");
      PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
      Write(CPURec, RS_DDB_REG, x"FF");
      WaitForClock(CPURec, 1);
      PinGet(PinsRec, PIN_PB, latch);
      AffirmIfEqual(id, latch, ext, "TC-LH5810-300 OPB captured the PB input value");
      Write(CPURec, RS_DDB_REG, x"00");
      Write(CPURec, RS_OPB_REG, x"00");
    end loop;
  end procedure test_300;

  -------------------------------------------------------------------------
  -- TC-LH5810-301 : DDBi=0 is an input (high impedance with no external
  -- driver); DDBi=1 drives PBi from OPBi. Each bit alone, with no external
  -- level and then with an external level.
  -------------------------------------------------------------------------
  procedure test_301(id : AlertLogIDType) is
    variable dir, latch, ext : std_logic_vector(7 downto 0);
  begin
    for pass in 0 to 1 loop
      for i in 0 to 7 loop
        dir := (others => '0');
        dir(i) := '1';
        latch := RV.RandSlv(0, 255, 8);
        if pass = 0 then
          ext := (others => 'Z');
        else
          ext := RV.RandSlv(0, 255, 8);
        end if;
        CheckPort(id, CPURec, PinsRec, RS_DDB_REG, RS_OPB_REG, PIN_PB, DRV_PB_PULL,
                  dir, latch, ext, "TC-LH5810-301 input bit high impedance / output bit driven from OPB");
      end loop;
    end loop;
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_301;

  -------------------------------------------------------------------------
  -- TC-LH5810-304 : reset makes PB0-PB7 inputs in high impedance. Outputs
  -- are programmed first, then RESET is held for three ΦOS cycles.
  -------------------------------------------------------------------------
  procedure test_304(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable got : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPB_REG, x"3C");
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"3C", "TC-LH5810-304 PB driven before the reset");

    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 5);   -- reset is applied in the background; wait for its release

    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-304 DDB is 00 after the reset");
    PinGet(PinsRec, PIN_PB, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-304 PB is high impedance after the reset");
  end procedure test_304;

  begin
    RV.InitSeed(seed_name("S03", SEED));
    Log("Random seed: " & seed_name("S03", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_PB_PULL, "ZZZZZZZZ");
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-300"); test_300(id);
    id := NewID("TC-LH5810-301"); test_301(id);
    id := NewID("TC-LH5810-304"); test_304(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S03;
