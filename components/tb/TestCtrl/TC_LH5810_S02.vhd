-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S02 : suite section 2, Port A (PA0-PA7).
--
-- Test cases TC-LH5810-200 to TC-LH5810-205. Reset tests (204) use the
-- reset control of the pin VC (CTRL_RESET). Pin levels are read raw, so 'Z'
-- and 'X' are caught. The external level on PA is set with PinDrive:
-- 'Z' lets the DUT drive the bit, a 0/1 level is an external input.
-------------------------------------------------------------------------------
architecture TC_LH5810_S02 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S02_Port_A");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- TC-LH5810-200 : each PA bit follows its own DDA bit. Direction patterns
  -- include 00, FF, AA, 55 and every one-hot value.
  -------------------------------------------------------------------------
  procedure test_200(id : AlertLogIDType) is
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
      CheckPort(id, CPURec, PinsRec, RS_DDA_REG, RS_OPA_REG, PIN_PA, DRV_PA_PULL,
                dir, latch, ext, "TC-LH5810-200 PA bit follows DDA");
    end loop;
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_200;

  -------------------------------------------------------------------------
  -- TC-LH5810-201 : DDAi=0 is an input (the pin is high impedance when no
  -- external driver is present); DDAi=1 drives PAi from OPAi. Checked for
  -- each bit alone, with no external level and then with an external level.
  -------------------------------------------------------------------------
  procedure test_201(id : AlertLogIDType) is
    variable dir, latch, ext : std_logic_vector(7 downto 0);
  begin
    for pass in 0 to 1 loop
      for i in 0 to 7 loop
        dir := (others => '0');
        dir(i) := '1';
        latch := RV.RandSlv(0, 255, 8);
        if pass = 0 then
          ext := (others => 'Z');                       -- no external driver
        else
          ext := RV.RandSlv(0, 255, 8);                 -- external level on inputs
        end if;
        CheckPort(id, CPURec, PinsRec, RS_DDA_REG, RS_OPA_REG, PIN_PA, DRV_PA_PULL,
                  dir, latch, ext, "TC-LH5810-201 input bit high impedance / output bit driven from OPA");
      end loop;
    end loop;
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_201;

  -------------------------------------------------------------------------
  -- TC-LH5810-202 : with DDA=FF, PA equals OPA for several patterns.
  -------------------------------------------------------------------------
  procedure test_202(id : AlertLogIDType) is
    variable latch : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      case n is
        when 0      => latch := x"00";
        when 1      => latch := x"FF";
        when 2      => latch := x"AA";
        when 3      => latch := x"55";
        when others => latch := RV.RandSlv(0, 255, 8);
      end case;
      CheckPort(id, CPURec, PinsRec, RS_DDA_REG, RS_OPA_REG, PIN_PA, DRV_PA_PULL,
                x"FF", latch, "ZZZZZZZZ", "TC-LH5810-202 PA equals OPA with DDA=FF");
    end loop;
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_202;

  -------------------------------------------------------------------------
  -- TC-LH5810-203 : with DDA=00, a PA read returns the pins and OPA captures
  -- them. Setting DDA=FF afterwards drives the captured value onto PA.
  -------------------------------------------------------------------------
  procedure test_203(id : AlertLogIDType) is
    variable ext, r, got : std_logic_vector(7 downto 0);
  begin
    ext := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_DDA_REG, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, ext);
    WaitForClock(CPURec, 1);

    Read(CPURec, RS_OPA_REG, r);
    AffirmIfEqual(id, to_x01(r), ext, "TC-LH5810-203 PA read returns the PA pins");

    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDA_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinGet(PinsRec, PIN_PA, got);
    AffirmIfEqual(id, got, ext, "TC-LH5810-203 OPA captured the PA value");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_203;

  -------------------------------------------------------------------------
  -- TC-LH5810-204 : reset makes PA an input in high impedance. Outputs are
  -- programmed first, then RESET is held for three ΦOS cycles.
  -------------------------------------------------------------------------
  procedure test_204(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable got : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_OPA_REG, x"5A");
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PA, x"5A", "TC-LH5810-204 PA driven before the reset");

    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 5);   -- reset is applied in the background; wait for its release

    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-204 DDA is 00 after the reset");
    PinGet(PinsRec, PIN_PA, got);
    AffirmIfEqual(id, got, "ZZZZZZZZ", "TC-LH5810-204 PA is high impedance after the reset");
  end procedure test_204;

  -------------------------------------------------------------------------
  -- TC-LH5810-205 : each DDAi goes 0 to 1 to 0 while OPA and the external
  -- level change. No step may drive an unintended value or contend, which
  -- the raw pin check catches (a contended bit reads 'X').
  -------------------------------------------------------------------------
  procedure test_205(id : AlertLogIDType) is
    variable dir : std_logic_vector(7 downto 0) := (others => '0');
  begin
    for i in 0 to 7 loop
      dir(i) := '1';
      CheckPort(id, CPURec, PinsRec, RS_DDA_REG, RS_OPA_REG, PIN_PA, DRV_PA_PULL,
                dir, RV.RandSlv(0, 255, 8), RV.RandSlv(0, 255, 8),
                "TC-LH5810-205 PA bit 0 to 1 transition");
      dir(i) := '0';
      CheckPort(id, CPURec, PinsRec, RS_DDA_REG, RS_OPA_REG, PIN_PA, DRV_PA_PULL,
                dir, RV.RandSlv(0, 255, 8), RV.RandSlv(0, 255, 8),
                "TC-LH5810-205 PA bit 1 to 0 transition");
    end loop;
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_205;

  begin
    RV.InitSeed(seed_name("S02", SEED));
    Log("Random seed: " & seed_name("S02", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_PA_PULL, "ZZZZZZZZ");
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-200"); test_200(id);
    id := NewID("TC-LH5810-201"); test_201(id);
    id := NewID("TC-LH5810-202"); test_202(id);
    id := NewID("TC-LH5810-203"); test_203(id);
    id := NewID("TC-LH5810-204"); test_204(id);
    id := NewID("TC-LH5810-205"); test_205(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S02;
