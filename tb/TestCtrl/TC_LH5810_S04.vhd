-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S04 : suite section 4, Port C and PΦ.
--
-- Test cases TC-LH5810-400, 401 and 402. PC0-PC7 are outputs driven by OPC.
-- PΦ (P_PHI) is pulsed by the CPU VC on a base-address write, which latches
-- D0-D7 into OPC on the falling edge (see vcCPUbus).
-------------------------------------------------------------------------------
architecture TC_LH5810_S04 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S04_Port_C_and_PHI");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- TC-LH5810-400 : PC equals OPC, and OPC reads back what was written.
  -------------------------------------------------------------------------
  procedure test_400(id : AlertLogIDType) is
    variable pat, r : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 11 loop
      case n is
        when 0      => pat := x"00";
        when 1      => pat := x"FF";
        when 2      => pat := x"AA";
        when 3      => pat := x"55";
        when others => pat := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_OPC_REG, pat);
      Read(CPURec, RS_OPC_REG, r);
      AffirmIfEqual(id, r, pat, "TC-LH5810-400 OPC readback");
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PC, pat, "TC-LH5810-400 PC equals OPC");
    end loop;
    Write(CPURec, RS_OPC_REG, x"00");
  end procedure test_400;

  -------------------------------------------------------------------------
  -- TC-LH5810-401 : the data on D0-D7 at the PΦ falling edge is the value
  -- stored in OPC. OPC is first set to a different value, so the check
  -- sees the latch and not the earlier write. Checked for several values.
  -------------------------------------------------------------------------
  procedure test_401(id : AlertLogIDType) is
    variable v, other, r : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      v := RV.RandSlv(0, 255, 8);
      other := not v;
      Write(CPURec, RS_OPC_REG, other);
      WaitForClock(CPURec, 1);

      Write(CPURec, RS_D, v);                  -- PΦ falling edge latches v
      Read(CPURec, RS_OPC_REG, r);
      AffirmIfEqual(id, r, v, "TC-LH5810-401 PΦ falling edge latches D0-D7 into OPC");
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PC, v, "TC-LH5810-401 PC shows the latched value");
    end loop;
    Write(CPURec, RS_OPC_REG, x"00");
  end procedure test_401;

  -------------------------------------------------------------------------
  -- TC-LH5810-402 : reset drives PC0-PC7 low. OPC is set to FF first, then
  -- RESET is held for three ΦOS cycles.
  -------------------------------------------------------------------------
  procedure test_402(id : AlertLogIDType) is
  begin
    Write(CPURec, RS_OPC_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PC, x"FF", "TC-LH5810-402 PC is FF before the reset");

    PinControl(PinsRec, CTRL_RESET, 3);
    WaitForClock(CPURec, 5);   -- reset is applied in the background; wait for its release
    PinCheck(id, PinsRec, PIN_PC, x"00", "TC-LH5810-402 PC is low after the reset");
  end procedure test_402;

  begin
    RV.InitSeed(seed_name("S04", SEED));
    Log("Random seed: " & seed_name("S04", SEED), ALWAYS);
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-400"); test_400(id);
    id := NewID("TC-LH5810-401"); test_401(id);
    id := NewID("TC-LH5810-402"); test_402(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S04;
