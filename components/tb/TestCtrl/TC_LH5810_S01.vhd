-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S01 : suite section 1, CPU interface and register access.
--
-- Test cases TC-LH5810-100 to TC-LH5810-117. TC-LH5810-106 checks F by
-- readback (lh5810.pdf p.72: F is read/write at RS=0111).
--
-- Each test case reports under its own alert ID, created with NewID.
-------------------------------------------------------------------------------
architecture TC_LH5810_S01 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  -------------------------------------------------------------------------
  -- Control: report and stop
  -------------------------------------------------------------------------
  ControlProc : process
  begin
    SetTestName("S01_CPU_Interface_Register_Access");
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
  -- Poll the IF register until (IF and mask) = value.
  -- ok is false when maxreads reads did not give the value.
  -------------------------------------------------------------------------
  procedure wait_IF(
    constant mask     : in  std_logic_vector(7 downto 0);
    constant value    : in  std_logic_vector(7 downto 0);
    constant maxreads : in  integer;
    variable ok       : out boolean
  ) is
    variable r : std_logic_vector(7 downto 0);
  begin
    ok := false;
    for i in 1 to maxreads loop
      Read(CPURec, RS_IF_REG, r);
      if (r and mask) = value then
        ok := true;
        exit;
      end if;
    end loop;
  end procedure wait_IF;

  -------------------------------------------------------------------------
  -- Send one serial byte into the receiver and wait for RD.
  -------------------------------------------------------------------------
  procedure receive_byte(
    constant b  : in  std_logic_vector(7 downto 0);
    variable ok : out boolean
  ) is
  begin
    Send(StreamTxRec, b);
    wait_IF(x"04", x"04", 500, ok);
  end procedure receive_byte;

  -------------------------------------------------------------------------
  -- TC-LH5810-100 : CPU register access via D0-D7, CS and RS.
  -------------------------------------------------------------------------
  procedure test_100(id : AlertLogIDType) is
    variable ReadData  : std_logic_vector(7 downto 0);
    variable WriteData : std_logic_vector(7 downto 0);

    procedure check_reg(
      constant RegName : in string;
      constant RSAddr  : in std_logic_vector(16 downto 0);
      constant TestVal : in std_logic_vector(7 downto 0)
    ) is
    begin
      Write(CPURec, RSAddr, TestVal);
      Read(CPURec, RSAddr, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), TestVal,
                    "TC-LH5810-100 " & RegName & " write/read of D0-D7");
    end procedure check_reg;

  begin
    -- Ports in output mode, so that the port reads return the latch values
    Write(CPURec, RS_DDA_REG, VAL_FF);
    Write(CPURec, RS_DDB_REG, VAL_FF);

    check_reg("OPA", RS_OPA_REG, VAL_A);
    check_reg("OPA", RS_OPA_REG, VAL_B);
    check_reg("OPA", RS_OPA_REG, VAL_C);
    check_reg("OPA", RS_OPA_REG, x"00");
    check_reg("OPA", RS_OPA_REG, x"FF");

    check_reg("OPB", RS_OPB_REG, VAL_A);
    check_reg("OPB", RS_OPB_REG, VAL_B);
    check_reg("OPB", RS_OPB_REG, VAL_C);
    check_reg("OPB", RS_OPB_REG, x"00");
    check_reg("OPB", RS_OPB_REG, x"FF");

    check_reg("DDA", RS_DDA_REG, x"A5");
    check_reg("DDA", RS_DDA_REG, x"5A");
    check_reg("DDB", RS_DDB_REG, x"3C");
    check_reg("DDB", RS_DDB_REG, x"C3");

    Write(CPURec, RS_DDA_REG, VAL_FF);
    for i in 0 to 100 loop
      WriteData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPA_REG, WriteData);
      Read(CPURec, RS_OPA_REG, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), WriteData,
                    "TC-LH5810-100 OPA randomized D0-D7 write/read");
    end loop;
  end procedure test_100;

  -------------------------------------------------------------------------
  -- TC-LH5810-101 : CS0 and RS3-RS0 select exactly one register.
  -- A read at RS=1110 / 1111 returns the port pins (spec 3-4-1), so the
  -- expected value is PortPins(latch, direction).
  -------------------------------------------------------------------------
  procedure test_101(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable dA, dB, lA, lB : std_logic_vector(7 downto 0);
  begin
    -- Four distinct values, one per RS address
    Write(CPURec, RS_DDA_REG, x"12");
    Write(CPURec, RS_DDB_REG, x"34");
    Write(CPURec, RS_OPA_REG, x"56");
    Write(CPURec, RS_OPB_REG, x"78");

    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"12", "TC-LH5810-101 RS=1100 selects DDA");
    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, x"34", "TC-LH5810-101 RS=1101 selects DDB");
    Read(CPURec, RS_OPA_REG, r);
    AffirmIfEqual(id, to_x01(r), PortPins(x"56", x"12"), "TC-LH5810-101 RS=1110 selects OPA (PA pins)");
    Read(CPURec, RS_OPB_REG, r);
    AffirmIfEqual(id, to_x01(r), PortPins(x"78", x"34"), "TC-LH5810-101 RS=1111 selects OPB (PB pins)");

    -- Boundary directions: all inputs, and all outputs
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_OPA_REG, x"A5");
    Read(CPURec, RS_OPA_REG, r);
    AffirmIfEqual(id, to_x01(r), x"FF", "TC-LH5810-101 PA inputs read the pull-ups");
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPB_REG, x"5A");
    Read(CPURec, RS_OPB_REG, r);
    AffirmIfEqual(id, to_x01(r), x"5A", "TC-LH5810-101 PB outputs read back the latch");

    -- Randomized: all four registers in every iteration
    for i in 0 to 100 loop
      dA := RV.RandSlv(0, 255, 8);
      dB := RV.RandSlv(0, 255, 8);
      lA := RV.RandSlv(0, 255, 8);
      lB := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_DDA_REG, dA);
      Write(CPURec, RS_DDB_REG, dB);
      Write(CPURec, RS_OPA_REG, lA);
      Write(CPURec, RS_OPB_REG, lB);

      Read(CPURec, RS_DDA_REG, r);
      AffirmIfEqual(id, r, dA, "TC-LH5810-101 iteration DDA");
      Read(CPURec, RS_DDB_REG, r);
      AffirmIfEqual(id, r, dB, "TC-LH5810-101 iteration DDB");
      Read(CPURec, RS_OPA_REG, r);
      AffirmIfEqual(id, to_x01(r), PortPins(lA, dA), "TC-LH5810-101 iteration OPA");
      Read(CPURec, RS_OPB_REG, r);
      AffirmIfEqual(id, to_x01(r), PortPins(lB, dB), "TC-LH5810-101 iteration OPB");
    end loop;

    -- Chip select: only CS2:CS1:CS0 = 011 with ME0 = 1 selects the chip
    -- (REQ-LH5810-0002; ME0 is part of the select, owner decision D9). For
    -- each of the 15 other combinations of CS0, CS1, /CS2 and ME0, a write
    -- to G must not change G, and a read must leave D0-D7 undriven.
    Write(CPURec, RS_G_REG, x"3C");
    for sel in 0 to 15 loop
      if sel /= OPT_SELECT_ON then
        SetModelOptions(CPURec, OPT_SELECT, sel);
        Write(CPURec, RS_G_REG, x"C3");
        Read(CPURec, RS_G_REG, r);
        SetModelOptions(CPURec, OPT_SELECT, OPT_SELECT_ON);
        AffirmIfEqual(id, r, "ZZZZZZZZ", "TC-LH5810-101 D undriven when not selected, ME0 /CS2 CS1 CS0 = " &
                      to_string(std_logic_vector(to_unsigned(sel, 4))));
        Read(CPURec, RS_G_REG, r);
        AffirmIfEqual(id, r, x"3C", "TC-LH5810-101 G unchanged by a write when not selected, ME0 /CS2 CS1 CS0 = " &
                      to_string(std_logic_vector(to_unsigned(sel, 4))));
      end if;
    end loop;
    Write(CPURec, RS_G_REG, x"00");
  end procedure test_101;

  -------------------------------------------------------------------------
  -- TC-LH5810-102 : U read puts the received byte on D0-D7 and clears RD.
  -------------------------------------------------------------------------
  procedure test_102(id : AlertLogIDType) is
    variable b, r : std_logic_vector(7 downto 0);
    variable ok : boolean;
  begin
    b := RV.RandSlv(0, 255, 8);
    receive_byte(b, ok);
    AffirmIf(id, ok, "TC-LH5810-102 RD is set after a serial byte");
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, b, "TC-LH5810-102 U holds the received byte on D0-D7");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(2) = '0', "TC-LH5810-102 RD is cleared by the U read");
  end procedure test_102;

  -------------------------------------------------------------------------
  -- TC-LH5810-103 : RS=0101 selects U exclusively.
  -------------------------------------------------------------------------
  procedure test_103(id : AlertLogIDType) is
    variable b, r : std_logic_vector(7 downto 0);
    variable ok : boolean;
  begin
    b := RV.RandSlv(0, 255, 8);
    receive_byte(b, ok);
    AffirmIf(id, ok, "TC-LH5810-103 RD is set after a serial byte");
    Write(CPURec, RS_DDA_REG, x"AA");
    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"AA", "TC-LH5810-103 RS=1100 returns DDA, not U");
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, b, "TC-LH5810-103 RS=0101 returns U");
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, b, "TC-LH5810-103 U is unchanged by a second read");
  end procedure test_103;

  -------------------------------------------------------------------------
  -- TC-LH5810-104 : the transmit-data write loads L, which is shifted out
  -- on SD0 as start, eight data bits (LSB first) and a stop bit.
  -- G = 00 steps the transmitter on every ΦOS cycle.
  -------------------------------------------------------------------------
  procedure test_104(id : AlertLogIDType) is
    variable pat   : std_logic_vector(7 downto 0);
    variable bits  : std_logic_vector(7 downto 0);
    variable stop  : std_logic;
    variable found : boolean;
    variable sd    : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_G_REG, x"00");
    -- SD0 is sampled 5 ns after each clock edge (set in the pin VC)
    PinControl(PinsRec, CTRL_SAMPLE, 5);
    for n in 0 to 4 loop
      case n is
        when 0      => pat := x"00";
        when 1      => pat := x"FF";
        when 2      => pat := x"AA";
        when 3      => pat := x"55";
        when others => pat := RV.RandSlv(0, 255, 8);
      end case;

      Write(CPURec, RS_L_REG, pat);

      -- Sample SD0 mid-cycle, after each rising ΦOS edge
      found := false;
      for k in 1 to 4 loop
        WaitForClock(CPURec, 1);
        PinGet(PinsRec, PIN_SD0, sd);
        if sd(0) = '0' then
          found := true;
          exit;
        end if;
      end loop;
      AffirmIf(id, found, "TC-LH5810-104 start bit appears on SD0 after the L write");

      -- The start bit was seen mid-cycle, so each later bit is 10 ns on
      -- (one ΦOS period) and is still sampled mid-cycle.
      for i in 0 to 7 loop
        PinGet(PinsRec, PIN_SD0, sd);
        bits(i) := sd(0);
      end loop;
      AffirmIfEqual(id, to_x01(bits), pat, "TC-LH5810-104 SD0 carries L, LSB first");

      PinGet(PinsRec, PIN_SD0, sd);
      stop := sd(0);
      AffirmIf(id, stop = '1', "TC-LH5810-104 stop bit is 1");
    end loop;
  end procedure test_104;

  -------------------------------------------------------------------------
  -- TC-LH5810-105 : TD is set when a transmission completes, and loading
  -- new data into L clears it.
  -------------------------------------------------------------------------
  procedure test_105(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable ok : boolean;
  begin
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_L_REG, x"5A");
    wait_IF(x"08", x"08", 200, ok);
    AffirmIf(id, ok, "TC-LH5810-105 TD is set when the transmission completes");

    Write(CPURec, RS_L_REG, x"33");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(3) = '0', "TC-LH5810-105 loading L clears TD");
  end procedure test_105;

  -------------------------------------------------------------------------
  -- TC-LH5810-106 : a CPU write to F stores D0-D7 in F (REQ-LH5810-0007,
  -- 1201, 1303). F is observed by reading it back: lh5810.pdf p.72 says F
  -- "can read/write data when the register is selected (0111)". Bit 7 is
  -- "X" in the PDF, so only F6 (SD0 mode), F5:F3 (FY) and F2:F0 (FX) are
  -- checked. All 256 bus values are written, so every FX/FY/F6 combination
  -- is stored with D7 both 0 and 1.
  -- Write-enable: writes to the other registers leave F unchanged, and a
  -- write to F leaves G, OPC and MSK unchanged.
  -------------------------------------------------------------------------
  procedure test_106(id : AlertLogIDType) is
    variable w, r : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 255 loop
      w := std_logic_vector(to_unsigned(n, 8));
      Write(CPURec, RS_F_REG, w);
      Read(CPURec, RS_F_REG, r);
      AffirmIfEqual(id, r(6 downto 0), w(6 downto 0),
                    "TC-LH5810-106 F6:F0 store D6:D0, D=" & to_hxstring(w));
    end loop;

    -- Other register writes do not reach F
    Write(CPURec, RS_F_REG, x"2A");
    Write(CPURec, RS_G_REG, x"D5");
    Write(CPURec, RS_OPC_REG, x"55");
    Write(CPURec, RS_MSK_REG, x"0F");
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPA_REG, x"55");
    Write(CPURec, RS_OPB_REG, x"55");
    Read(CPURec, RS_F_REG, r);
    AffirmIfEqual(id, r(6 downto 0), "0101010",
                  "TC-LH5810-106 F unchanged by writes to other registers");

    -- A write to F does not reach the other registers
    Write(CPURec, RS_F_REG, x"55");
    Read(CPURec, RS_G_REG, r);
    AffirmIfEqual(id, r, x"D5", "TC-LH5810-106 G unchanged by the F write");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"55", "TC-LH5810-106 OPC unchanged by the F write");
    Read(CPURec, RS_MSK_REG, r);
    AffirmIfEqual(id, r(3 downto 0), x"F", "TC-LH5810-106 MSK unchanged by the F write");

    -- Restore: F6 = 0 (normal serial output), ports and masks off
    Write(CPURec, RS_F_REG, x"00");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_OPC_REG, x"00");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    Write(CPURec, RS_OPA_REG, x"00");
    Write(CPURec, RS_OPB_REG, x"00");
  end procedure test_106;

  -------------------------------------------------------------------------
  -- TC-LH5810-107 : OPC is readable and writable, PC shows OPC, and a
  -- PΦ falling edge latches the data bus into OPC (a base-address write
  -- of the VC pulses PΦ with the data on D0-D7).
  -------------------------------------------------------------------------
  procedure test_107(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_OPC_REG, x"A5");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"A5", "TC-LH5810-107 OPC CPU write/read");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PC, x"A5", "TC-LH5810-107 PC pins show OPC");

    Write(CPURec, RS_OPC_REG, x"00");
    Write(CPURec, RS_D, x"3C");   -- PΦ falling edge latches 3C
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"3C", "TC-LH5810-107 PΦ falling edge latches D0-D7 into OPC");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PC, x"3C", "TC-LH5810-107 PC follows the latched OPC");

    Write(CPURec, RS_OPC_REG, x"FF");
    Write(CPURec, RS_D, x"F0");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"F0", "TC-LH5810-107 second PΦ latch");
  end procedure test_107;

  -------------------------------------------------------------------------
  -- TC-LH5810-108 : G register read/write.
  -------------------------------------------------------------------------
  procedure test_108(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 19 loop
      case n is
        when 0      => WriteData := x"00";
        when 1      => WriteData := x"FF";
        when 2      => WriteData := x"AA";
        when 3      => WriteData := x"55";
        when others => WriteData := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_G_REG, WriteData);
      Read(CPURec, RS_G_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-108 G write/read");
    end loop;
    Write(CPURec, RS_G_REG, x"00");
  end procedure test_108;

  -------------------------------------------------------------------------
  -- TC-LH5810-109 : MSK bits 3:0 are written and read back. MSK read bits
  -- 7:4 are CL1, SD1, PB7 and IRQ. PB7 and IRQ are driven here; CL1 and
  -- SD1 are checked at their idle levels only, because the UART transmitter
  -- VC owns those pins.
  -------------------------------------------------------------------------
  procedure test_109(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable pbv : std_logic_vector(7 downto 0);
    variable irqv : std_logic;
  begin
    Write(CPURec, RS_DDB_REG, x"00");      -- PB7 is an input
    Write(CPURec, RS_MSK_REG, x"00");

    for m in 0 to 15 loop
      Write(CPURec, RS_MSK_REG, std_logic_vector(to_unsigned(m, 8)));
      Read(CPURec, RS_MSK_REG, r);
      AffirmIfEqual(id, r(3 downto 0), std_logic_vector(to_unsigned(m, 4)),
                    "TC-LH5810-109 MSK3:0 write/read");
    end loop;

    Write(CPURec, RS_MSK_REG, x"00");
    for pb in 0 to 1 loop
      for irq in 0 to 1 loop
        pbv := (others => '1');
        if pb = 0 then
          pbv(7) := '0';
        end if;
        if irq = 0 then
          irqv := '0';
        else
          irqv := '1';
        end if;
        PinDrive(PinsRec, DRV_PB_PULL, pbv);
        PinDrive(PinsRec, DRV_IRQ, (0 => irqv, others => '0'));
        WaitForClock(CPURec, 2);

        Read(CPURec, RS_MSK_REG, r);
        AffirmIfEqual(id, r(5), pbv(7), "TC-LH5810-109 MSK read bit 5 = PB7");
        AffirmIfEqual(id, r(4), irqv,   "TC-LH5810-109 MSK read bit 4 = IRQ");
        AffirmIfEqual(id, r(6), '1',    "TC-LH5810-109 MSK read bit 6 = SD1 (idle high)");
        AffirmIfEqual(id, r(7), '0',    "TC-LH5810-109 MSK read bit 7 = CL1 (idle low)");
      end loop;
    end loop;

    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_IRQ, x"00");
  end procedure test_109;

  -------------------------------------------------------------------------
  -- TC-LH5810-110 : IF0 and IF1 follow CPU writes; RD and TD ignore them
  -- and follow the hardware.
  -------------------------------------------------------------------------
  procedure test_110(id : AlertLogIDType) is
    variable r0, r : std_logic_vector(7 downto 0);
    variable b : std_logic_vector(7 downto 0);
    variable ok : boolean;
  begin
    PinDrive(PinsRec, DRV_IRQ, x"00");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_G_REG, x"00");

    Write(CPURec, RS_IF_REG, x"00");
    Read(CPURec, RS_IF_REG, r0);
    Write(CPURec, RS_IF_REG, x"0F");
    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(1 downto 0), "11", "TC-LH5810-110 IF0 and IF1 follow the CPU write");
    AffirmIfEqual(id, r(3 downto 2), r0(3 downto 2), "TC-LH5810-110 CPU writes do not change RD and TD");
    Write(CPURec, RS_IF_REG, x"00");
    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(1 downto 0), "00", "TC-LH5810-110 IF0 and IF1 clear by CPU write of 0");

    -- RD set by the hardware is not cleared by a CPU write
    b := RV.RandSlv(0, 255, 8);
    receive_byte(b, ok);
    AffirmIf(id, ok, "TC-LH5810-110 RD is set by a serial byte");
    Write(CPURec, RS_IF_REG, x"00");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(2) = '1', "TC-LH5810-110 CPU write of 0 does not clear RD");
    Read(CPURec, RS_U_READ, r);      -- U read clears RD

    -- TD set by the hardware is not cleared by a CPU write
    Write(CPURec, RS_L_REG, x"69");
    wait_IF(x"08", x"08", 200, ok);
    AffirmIf(id, ok, "TC-LH5810-110 TD is set when the transmission completes");
    Write(CPURec, RS_IF_REG, x"00");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(3) = '1', "TC-LH5810-110 CPU write of 0 does not clear TD");
  end procedure test_110;

  -------------------------------------------------------------------------
  -- TC-LH5810-111 : DDA write/read.
  -------------------------------------------------------------------------
  procedure test_111(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      case n is
        when 0      => WriteData := x"00";
        when 1      => WriteData := x"FF";
        when 2      => WriteData := x"AA";
        when 3      => WriteData := x"55";
        when others => WriteData := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_DDA_REG, WriteData);
      Read(CPURec, RS_DDA_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-111 DDA write/read");
    end loop;
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_111;

  -------------------------------------------------------------------------
  -- TC-LH5810-112 : DDB write/read, and each DDBi sets the direction of PBi.
  -------------------------------------------------------------------------
  procedure test_112(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    for n in 0 to 7 loop
      case n is
        when 0      => WriteData := x"00";
        when 1      => WriteData := x"FF";
        when 2      => WriteData := x"AA";
        when 3      => WriteData := x"55";
        when others => WriteData := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_DDB_REG, WriteData);
      Read(CPURec, RS_DDB_REG, ReadData);
      AffirmIfEqual(id, ReadData, WriteData, "TC-LH5810-112 DDB write/read");
    end loop;

    Write(CPURec, RS_OPB_REG, x"A5");
    Write(CPURec, RS_DDB_REG, x"FF");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"A5", "TC-LH5810-112 DDB=FF: PB outputs follow OPB");
    Write(CPURec, RS_DDB_REG, x"00");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"FF", "TC-LH5810-112 DDB=00: PB inputs are not driven");
    Write(CPURec, RS_DDB_REG, x"0F");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"F5", "TC-LH5810-112 DDB=0F: only PB3:0 are driven");
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_112;

  -------------------------------------------------------------------------
  -- TC-LH5810-113 : OPA write; with DDA=FF the PA pins follow OPA.
  -------------------------------------------------------------------------
  procedure test_113(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDA_REG, x"FF");
    for n in 0 to 7 loop
      case n is
        when 0      => WriteData := x"00";
        when 1      => WriteData := x"FF";
        when 2      => WriteData := x"A5";
        when 3      => WriteData := x"3C";
        when 4      => WriteData := x"F0";
        when others => WriteData := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_OPA_REG, WriteData);
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PA, WriteData, "TC-LH5810-113 PA pins follow OPA when DDA=FF");
      Read(CPURec, RS_OPA_REG, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), WriteData, "TC-LH5810-113 OPA readback");
    end loop;
    Write(CPURec, RS_DDA_REG, x"00");
  end procedure test_113;

  -------------------------------------------------------------------------
  -- TC-LH5810-114 : a CPU read of PA returns the PA input pins.
  -------------------------------------------------------------------------
  procedure test_114(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
    variable pat : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDA_REG, x"00");
    for n in 0 to 4 loop
      case n is
        when 0      => pat := x"A5";
        when 1      => pat := x"3C";
        when 2      => pat := x"F0";
        when 3      => pat := x"0F";
        when others => pat := RV.RandSlv(0, 255, 8);
      end case;
      PinDrive(PinsRec, DRV_PA_PULL, pat);
      WaitForClock(CPURec, 1);
      Read(CPURec, RS_OPA_REG, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), pat, "TC-LH5810-114 PA input pins read on the CPU read");
    end loop;
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
  end procedure test_114;

  -------------------------------------------------------------------------
  -- TC-LH5810-115 : OPB write; with DDB=FF the PB pins follow OPB.
  -------------------------------------------------------------------------
  procedure test_115(id : AlertLogIDType) is
    variable WriteData, ReadData : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDB_REG, x"FF");
    for n in 0 to 7 loop
      case n is
        when 0      => WriteData := x"00";
        when 1      => WriteData := x"FF";
        when 2      => WriteData := x"A5";
        when 3      => WriteData := x"3C";
        when 4      => WriteData := x"F0";
        when others => WriteData := RV.RandSlv(0, 255, 8);
      end case;
      Write(CPURec, RS_OPB_REG, WriteData);
      WaitForClock(CPURec, 1);
      PinCheck(id, PinsRec, PIN_PB, WriteData, "TC-LH5810-115 PB pins follow OPB when DDB=FF");
      Read(CPURec, RS_OPB_REG, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), WriteData, "TC-LH5810-115 OPB readback");
    end loop;
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_115;

  -------------------------------------------------------------------------
  -- TC-LH5810-116 : a CPU read of PB returns the PB input pins.
  -------------------------------------------------------------------------
  procedure test_116(id : AlertLogIDType) is
    variable ReadData : std_logic_vector(7 downto 0);
    variable pat : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_DDB_REG, x"00");
    for n in 0 to 4 loop
      case n is
        when 0      => pat := x"A5";
        when 1      => pat := x"3C";
        when 2      => pat := x"F0";
        when 3      => pat := x"0F";
        when others => pat := RV.RandSlv(0, 255, 8);
      end case;
      PinDrive(PinsRec, DRV_PB_PULL, pat);
      WaitForClock(CPURec, 1);
      Read(CPURec, RS_OPB_REG, ReadData);
      AffirmIfEqual(id, to_x01(ReadData), pat, "TC-LH5810-116 PB input pins read on the CPU read");
    end loop;
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_116;

  -------------------------------------------------------------------------
  -- TC-LH5810-117 : RS=0100 with R/W=0 resets the divider. CL0 is the last
  -- stage of the divider, so the reset also pulls it low. After the reset the
  -- first CL0 rising edge comes after half a period, whatever the divider phase
  -- and the CL0 level were before it. G = 12: divide by 128, CL0 enabled.
  -- Each reset is done from a known CL0 level: Level, then Phase more clocks.
  -------------------------------------------------------------------------
  procedure wait_cl0(
    constant Level : in  std_logic;
    variable ok    : out boolean
  ) is
    variable v : std_logic_vector(7 downto 0);
  begin
    ok := false;
    for i in 1 to 300 loop
      PinGet(PinsRec, PIN_CL0, v);
      if to_x01(v(0)) = Level then
        ok := true;
        exit;
      end if;
      WaitForClock(CPURec, 1);
    end loop;
  end procedure wait_cl0;

  procedure reset_and_measure(
    constant id    : in  AlertLogIDType;
    constant Level : in  std_logic;    -- CL0 level before the reset
    constant Phase : in  positive;     -- clocks from the CL0 edge to the reset, less than 60
    variable dt    : out time          -- from the end of the reset to the CL0 rising edge
  ) is
    variable v    : std_logic_vector(7 downto 0);
    variable ok   : boolean;
    variable last : integer;
    variable t0   : time;
    constant msg  : string := "TC-LH5810-117 CL0=" & to_string(Level) & " phase " & to_string(Phase) & ": ";
  begin
    wait_cl0(not Level, ok);
    AffirmIf(id, ok, msg & "CL0 runs before the reset");
    wait_cl0(Level, ok);
    WaitForClock(CPURec, Phase);
    PinGet(PinsRec, PIN_CL0, v);
    AffirmIf(id, to_x01(v(0)) = Level, msg & "CL0 has the wanted level before the reset");

    Write(CPURec, RS_RESET_DIV, x"00");
    t0 := now;
    PinGet(PinsRec, PIN_CL0, v);
    AffirmIf(id, to_x01(v(0)) = '0', msg & "CL0 is low after the reset");
    wait_cl0('1', ok);
    AffirmIf(id, ok, msg & "CL0 rises after the reset");
    QueryCount(PinsRec, Q_CL0_LAST_NS, last);
    dt := last * 1 ns - t0;
  end procedure reset_and_measure;

  procedure test_117(id : AlertLogIDType) is
    type time_array is array (natural range <>) of time;
    constant PHASES : integer_vector(0 to 2) := (3, 17, 41);
    variable dt     : time_array(0 to 5);
  begin
    Write(CPURec, RS_G_REG, x"12");

    for i in PHASES'range loop
      reset_and_measure(id, '0', PHASES(i), dt(2 * i));
      reset_and_measure(id, '1', PHASES(i), dt(2 * i + 1));
    end loop;

    for i in 1 to dt'high loop
      AffirmIf(id, dt(i) = dt(0),
               "TC-LH5810-117 first CL0 rising edge after the reset is at the same time, whatever the CL0 level and phase before it"
               & " (" & to_string(dt(i)) & ", first " & to_string(dt(0)) & ")");
    end loop;
    AffirmIf(id, dt(0) > 0 ns and dt(0) <= 650 ns,
             "TC-LH5810-117 first rising edge comes within 64 ΦOS cycles of the reset");

    Write(CPURec, RS_G_REG, x"00");
  end procedure test_117;
  begin
    RV.InitSeed(seed_name("S01", SEED));
    Log("Random seed: " & seed_name("S01", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");

    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-100"); test_100(id);
    id := NewID("TC-LH5810-101"); test_101(id);
    id := NewID("TC-LH5810-102"); test_102(id);
    id := NewID("TC-LH5810-103"); test_103(id);
    id := NewID("TC-LH5810-104"); test_104(id);
    id := NewID("TC-LH5810-105"); test_105(id);
    id := NewID("TC-LH5810-106"); test_106(id);
    id := NewID("TC-LH5810-107"); test_107(id);
    id := NewID("TC-LH5810-108"); test_108(id);
    id := NewID("TC-LH5810-109"); test_109(id);
    id := NewID("TC-LH5810-110"); test_110(id);
    id := NewID("TC-LH5810-111"); test_111(id);
    id := NewID("TC-LH5810-112"); test_112(id);
    id := NewID("TC-LH5810-113"); test_113(id);
    id := NewID("TC-LH5810-114"); test_114(id);
    id := NewID("TC-LH5810-115"); test_115(id);
    id := NewID("TC-LH5810-116"); test_116(id);
    id := NewID("TC-LH5810-117"); test_117(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S01;
