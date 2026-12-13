-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S12 : suite section 12, data bus and external interface.
--
-- Test cases TC-LH5810-1200 to TC-LH5810-1203.
-------------------------------------------------------------------------------
architecture TC_LH5810_S12 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  ControlProc : process
  begin
    SetTestName("S12_Data_Bus_External_Interface");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- TC-LH5810-1200 : D0-D7 carry write data in and read data out for every
  -- accessible register.
  -------------------------------------------------------------------------
  procedure test_1200(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 5 loop
      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_G_REG, WriteData);
      Read(CPURec, RS_G_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1200 G over D0-D7");

      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_DDA_REG, WriteData);
      Read(CPURec, RS_DDA_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1200 DDA over D0-D7");

      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_DDB_REG, WriteData);
      Read(CPURec, RS_DDB_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1200 DDB over D0-D7");

      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPC_REG, WriteData);
      Read(CPURec, RS_OPC_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-1200 OPC over D0-D7");

      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_MSK_REG, WriteData);
      Read(CPURec, RS_MSK_REG, ReadData);
      AffirmIfEqual(id, ReadData(3 downto 0), WriteData(3 downto 0), "TC-LH5810-1200 MSK over D0-D3");

      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_IF_REG, WriteData);
      Read(CPURec, RS_IF_REG, ReadData);
      AffirmIfEqual(id, ReadData(1 downto 0), WriteData(1 downto 0), "TC-LH5810-1200 IF over D0-D1");
    end loop;
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_1200;

  -------------------------------------------------------------------------
  -- TC-LH5810-1201 : only the selected register drives D0-D7 on a read. Two
  -- registers hold different values; each read returns its own value, never
  -- a mix of the two.
  -------------------------------------------------------------------------
  procedure test_1201(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
    variable gv, dv : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      gv := RV.RandSlv(0, 255, 8);
      dv := not gv;
      Write(CPURec, RS_G_REG, gv);
      Write(CPURec, RS_DDA_REG, dv);

      Read(CPURec, RS_G_REG, ReadData);
      AffirmIfEqual(id, ReadData, gv, "TC-LH5810-1201 read of G returns G only");
      Read(CPURec, RS_DDA_REG, ReadData);
      AffirmIfEqual(id, ReadData, dv, "TC-LH5810-1201 read of DDA returns DDA only");
    end loop;
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_1201;

  -------------------------------------------------------------------------
  -- TC-LH5810-1202 : D0-D7 are released (high impedance) outside a read.
  -------------------------------------------------------------------------
  procedure test_1202(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
    variable DataPins : std_logic_vector(7 downto 0);
    variable released : boolean;
  begin
    -- D is sampled 5 ns after each clock edge (set in the pin VC)
    PinControl(PinsRec, CTRL_SAMPLE, 5);
    released := true;
    for i in 1 to 5 loop
      PinGet(PinsRec, PIN_D, DataPins);
      if DataPins /= "ZZZZZZZZ" then
        released := false;
      end if;
    end loop;

    Read(CPURec, RS_G_REG, ReadData);
    for i in 1 to 5 loop
      PinGet(PinsRec, PIN_D, DataPins);
      if DataPins /= "ZZZZZZZZ" then
        released := false;
      end if;
    end loop;

    Write(CPURec, RS_G_REG, x"5A");
    for i in 1 to 5 loop
      PinGet(PinsRec, PIN_D, DataPins);
      if DataPins /= "ZZZZZZZZ" then
        released := false;
      end if;
    end loop;

    AffirmIf(id, released, "TC-LH5810-1202 D0-D7 are high impedance outside read cycles");
    Write(CPURec, RS_G_REG, x"00");
  end procedure test_1202;

  -------------------------------------------------------------------------
  -- TC-LH5810-1203 : walking-1, walking-0 and fixed patterns over every bit
  -- of D0-D7, on registers that take all eight bits.
  -------------------------------------------------------------------------
  procedure test_1203(id : AlertLogIDType) is
    variable pat, ReadData : std_logic_vector(7 downto 0);
  begin
    for bit in 0 to 7 loop
      pat := (others => '0');
      pat(bit) := '1';
      Write(CPURec, RS_G_REG, pat);
      Read(CPURec, RS_G_REG, ReadData);
      AffirmIfEqual(id, ReadData, pat, "TC-LH5810-1203 walking-1 on G");

      pat := (others => '1');
      pat(bit) := '0';
      Write(CPURec, RS_DDA_REG, pat);
      Read(CPURec, RS_DDA_REG, ReadData);
      AffirmIfEqual(id, ReadData, pat, "TC-LH5810-1203 walking-0 on DDA");
    end loop;

    for n in 0 to 3 loop
      case n is
        when 0      => pat := x"00";
        when 1      => pat := x"FF";
        when 2      => pat := x"AA";
        when others => pat := x"55";
      end case;
      Write(CPURec, RS_OPC_REG, pat);
      Read(CPURec, RS_OPC_REG, ReadData);
      AffirmIfEqual(id, ReadData, pat, "TC-LH5810-1203 fixed pattern on OPC");
    end loop;

    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_OPC_REG, x"00");
  end procedure test_1203;
  begin
    RV.InitSeed(seed_name("S12", SEED));
    Log("Random seed: " & seed_name("S12", SEED), ALWAYS);
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-1200"); test_1200(id);
    id := NewID("TC-LH5810-1201"); test_1201(id);
    id := NewID("TC-LH5810-1202"); test_1202(id);
    id := NewID("TC-LH5810-1203"); test_1203(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S12;
