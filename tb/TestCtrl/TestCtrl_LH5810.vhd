-- SPDX-License-Identifier: GPL-3.0-or-later

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library osvvm;
context osvvm.OsvvmContext;
use osvvm.ScoreboardPkg_slv.all;
use osvvm.RandomPkg.all;
library osvvm_common;
context osvvm_common.OsvvmCommonContext;

library work;
use work.LH5810_TbPkg.all;



entity TestCtrl_LH5810 is
  generic (
    -- Random seed variant: 0 = the fixed seeds of the default regression
    SEED : integer := 0
  );
  port (
    nReset       : in    std_logic;
    StreamTxRec  : inout StreamRecType;
    StreamRxRec  : inout StreamRecType;
    CPURec       : inout AddressBusRecType;
    PortsRec     : inout StreamRecType;
    -- Pin model (vcLH5810Pins): observes the DUT pins, drives IRQ and the pull-ups
    PinsRec      : inout StreamRecType;
    -- DUT serial pins, read by the serial transmission and modulation sections (S09, S10)
    SD0Obs       : in    std_logic;
    CL0Obs       : in    std_logic;
    -- Wait controller (S07): ΦOS, WAIT, DME0 and DME1 observed directly, and
    -- W0, W1, ME0, ME1 driven directly (MemDrv = W1 W0 ME1 ME0). The harness
    -- ORs MemDrv with the CPU bus VC outputs. Sections that do not drive
    -- MemDrv leave it at 0.
    PhiObs       : in    std_logic := '0';
    WaitObs      : in    std_logic := '0';
    DME0Obs      : in    std_logic := '0';
    DME1Obs      : in    std_logic := '0';
    MemDrv       : out   std_logic_vector(3 downto 0) := (others => '0')
  );
end entity TestCtrl_LH5810;


architecture UartTest1 of TestCtrl_LH5810 is

  -- RS Address definitions
  constant RS_RESET_DIV : std_logic_vector(16 downto 0) := "00000000000000100";
  constant RS_U_READ    : std_logic_vector(16 downto 0) := "00000000000000101";
  constant RS_L_REG     : std_logic_vector(16 downto 0) := "00000000000000110";
  constant RS_F_REG     : std_logic_vector(16 downto 0) := "00000000000000111";
  constant RS_OPC_REG   : std_logic_vector(16 downto 0) := "00000000000001000";
  constant RS_G_REG     : std_logic_vector(16 downto 0) := "00000000000001001";
  constant RS_MSK_REG   : std_logic_vector(16 downto 0) := "00000000000001010";
  constant RS_IF_REG    : std_logic_vector(16 downto 0) := "00000000000001011";
  constant RS_DDA_REG   : std_logic_vector(16 downto 0) := "00000000000001100";
  constant RS_DDB_REG   : std_logic_vector(16 downto 0) := "00000000000001101";
  constant RS_OPA_REG   : std_logic_vector(16 downto 0) := "00000000000001110";
  constant RS_OPB_REG   : std_logic_vector(16 downto 0) := "00000000000001111";

  -- Extended RS definitions (for VC control only)
  -- when RS_D is sent to VC, only D bus is set, all others remain inactive
  constant RS_D         : std_logic_vector(16 downto 0) := "00000000000000000";

  constant VAL_A        : std_logic_vector(7 downto 0) := x"A5";  -- 1010_0101
  constant VAL_B        : std_logic_vector(7 downto 0) := x"3C";  -- 0011_1100
  constant VAL_C        : std_logic_vector(7 downto 0) := x"F0";  -- 1111_0000
  constant VAL_HALF     : std_logic_vector(7 downto 0) := x"0F";  -- half byte mask


  signal TestDone : BarrierType;
  signal UART_SB : ScoreboardIDType;
  shared variable RV : RandomPType;

  -- ============================================================
  -- TEST 01 : Check the values of registers attached to 
  --           ports A, B or C after reset
  --           DDA, DDB, OPA, OPB, OPC must be 0x00
  -- ============================================================
  procedure test_01_state_after_reset(signal CPURec : inout AddressBusRecType) is
    variable Data         : std_logic_vector(7 downto 0);
  begin
    Log("Test 01 : LH5810 register state after reset", INFO);
    Read(CPURec, RS_DDA_REG, Data);
    AffirmIfEqual(Data, X"00", "PA direction error: ");

    Read(CPURec, RS_DDB_REG, Data);
    AffirmIfEqual(Data, X"00", "PB direction error: ");

    Read(CPURec, RS_OPA_REG, Data);
    AffirmIfEqual(Data, X"FF", "PA value error: ");
    Read(CPURec, RS_OPB_REG, Data);
    AffirmIfEqual(Data, X"FF", "PB value error: ");

    -- PC output only
    Read(CPURec, RS_OPC_REG, Data);
    AffirmIfEqual(Data, X"00", "PC value error: ");
  end procedure test_01_state_after_reset;

  -- ============================================================
  -- TEST 02 : Check PA port
  -- ============================================================
  procedure test_02_port_A(
    signal CPURec   : inout AddressBusRecType;
    signal PortsRec : inout StreamRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
  begin
    Log("Test 02 : PA port tests", INFO);
    -- output mode
    Write(CPURec, RS_DDA_REG, X"FF");
    for i in 0 to 255 loop
      -- write PA thru CPU interface
      Data := std_logic_vector(to_unsigned(i, 8));
      Write(CPURec, RS_OPA_REG, Data);

      -- read PA port
      PortsRec.ParamToModel <= "00"; -- PA port
      Get(PortsRec, PortData);
      AffirmIfEqual(PortData, Data, "PA value error: ");
    end loop;
  end procedure test_02_port_A;

  -- ============================================================
  -- TEST 03 : Check heterogeneous directions on PA port
  -- ============================================================
  procedure test_02_heterogeneous_directions_on_port_A(
    signal CPURec   : inout AddressBusRecType;
    signal PortsRec : inout StreamRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
  begin
    Log("Test 03 : heterogeneous direction on PA", INFO);

    -- write "VAL_HALF" in PA and configure PA in output on bit [3:0] only
    Write(CPURec, RS_OPA_REG, VAL_HALF);
    Write(CPURec, RS_DDA_REG, VAL_HALF);

    WaitForClock(CPURec, 2);

    -- MSB of PA are pulled up (so 0xF), LSB are also 0xF (LSB of VAL_HALF)
    PortsRec.ParamToModel <= "00"; -- PA port
    Get(PortsRec, PortData);
    AffirmIfEqual(PortData, x"FF", "PA value error: ");

    -- configure the whole PA in output
    Write(CPURec, RS_DDA_REG, VAL_HALF);
  end procedure test_02_heterogeneous_directions_on_port_A;

  -- ============================================================
  -- TEST 04 : Check PB port
  -- ============================================================
  procedure test_04_port_B(
    signal CPURec   : inout AddressBusRecType;
    signal PortsRec : inout StreamRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
    variable RegData      : std_logic_vector(7 downto 0);
  begin
    Log("Test 04.a : simple tests on PB port", INFO);

    -- write "VAL_B" in PB and configure PB in output
    Write(CPURec, RS_OPB_REG, VAL_B);
    Write(CPURec, RS_DDB_REG, x"FF");

    PortsRec.ParamToModel <= "01"; -- PB port
    Get(PortsRec, PortData);
    AffirmIfEqual(PortData, VAL_B, "PB value error: ");

    Read(CPURec, RS_OPB_REG, Data);
    AffirmIfEqual(Data, VAL_B, "PB value error: ");

    -- check PB direction (read DDB)
    Read(CPURec, RS_DDB_REG, Data);
    AffirmIfEqual(Data, x"FF", "DDB value error: ");

    Log("Test 04.b : random values on PB port", INFO);
    -- configure PB port
    Write(CPURec, RS_OPB_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"FF");

    -- check value on PB port
    PortsRec.ParamToModel <= "01"; -- PB port
    Get(PortsRec, PortData);
    AffirmIfEqual(PortData, x"00", "PB value error: ");

    -- check value in OPB_REG
    Read(CPURec, RS_OPB_REG, Data);
    AffirmIfEqual(Data, x"00", "PB value error: ");

    for i in 0 to 100 loop
      Data := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPB_REG, Data);

      -- check value on PB port
      PortsRec.ParamToModel <= "01"; -- PB port
      Get(PortsRec, PortData);
      AffirmIfEqual(PortData, Data, "PB value error: ");

      -- check value in OPB_REG
      Read(CPURec, RS_OPB_REG, RegData);
      AffirmIfEqual(RegData, Data, "PB value error: ");
    end loop;

    -- check PB direction (read DDB)
    Read(CPURec, RS_DDB_REG, Data);
    AffirmIfEqual(Data, x"FF", "DDB value error: ");
  end procedure test_04_port_B;

  -- ============================================================
  -- TEST 05 : Check heterogeneous directions on PB port
  -- ============================================================
  procedure test_05_heterogeneous_directions_on_port_B(
    signal CPURec   : inout AddressBusRecType;
    signal PortsRec : inout StreamRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
  begin
    Log("Test 05 : heterogeneous direction on PB port", INFO);

    -- write "VAL_HALF" in PB and configure PB in output on bit [3:0] only
    Write(CPURec, RS_OPB_REG, VAL_HALF);
    Write(CPURec, RS_DDB_REG, VAL_HALF);

    WaitForClock(CPURec, 2);

    -- MSB of PB are pulled up (so 0xF), LSB are also 0xF (LSB of VAL_HALF)
    PortsRec.ParamToModel <= "01"; -- PB port
    Get(PortsRec, PortData);
    AffirmIfEqual(PortData, x"FF", "PB value error: ");

    -- configure the whole PB in output
    Write(CPURec, RS_DDB_REG, VAL_HALF);
  end procedure test_05_heterogeneous_directions_on_port_B;

  -- ============================================================
  -- TEST 06 : Check PC port
  -- ============================================================
  procedure test_06_PC_port(
    signal CPURec   : inout AddressBusRecType;
    signal PortsRec : inout StreamRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
    variable RegData      : std_logic_vector(7 downto 0);
  begin
    Log("Test 06 : check PC port", INFO);

    -- PC is always in output
    Write(CPURec, RS_OPC_REG, x"00");

    -- check value on PC port
    PortsRec.ParamToModel <= "10"; -- PC port
    Get(PortsRec, PortData);
    AffirmIfEqual(PortData, x"00", "PC value error: ");

    -- check value in OPC_REG
    Read(CPURec, RS_OPC_REG, Data);
    AffirmIfEqual(Data, x"00", "PC value error: ");

    for i in 0 to 100 loop
      Data := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPC_REG, Data);

      -- check value on PC port
      PortsRec.ParamToModel <= "10"; -- PC port
      Get(PortsRec, PortData);
      AffirmIfEqual(PortData, Data, "PC value error: ");

      -- check value in OPC_REG
      Read(CPURec, RS_OPC_REG, RegData);
      AffirmIfEqual(RegData, Data, "PC value error: ");
    end loop;
  end procedure test_06_PC_port;

  -- ============================================================
  -- TEST 07 : Check PC port sample by P_PHI
  -- ============================================================
  procedure test_07_PC_port_sample_by_P_PHI(signal CPURec : inout AddressBusRecType) is
    variable Data         : std_logic_vector(7 downto 0);
    variable RegData      : std_logic_vector(7 downto 0);
  begin
    Log("Test 07 : check PC sample by P_PHI", INFO);

    Data := x"97";
    Write(CPURec, RS_D, Data);

    Read(CPURec, RS_OPC_REG, RegData);
    AffirmIfEqual(RegData, Data, "PC value error: ");

    Data := x"55";
    Write(CPURec, RS_D, Data);

    Read(CPURec, RS_OPC_REG, RegData);
    AffirmIfEqual(RegData, Data, "PC value error: ");
  end procedure test_07_PC_port_sample_by_P_PHI;

  -- ============================================================
  -- TEST 08 : Check clock divider
  -- ============================================================
  procedure test_08_clock_divider(signal CPURec : inout AddressBusRecType) is
    variable Data         : std_logic_vector(7 downto 0);
  begin
    Log("Test 08 : check clock divider", INFO);

    -- div 2
    Read(CPURec, RS_G_REG, Data);
    Data := (Data and x"F0") or x"10" or x"01";
    Write(CPURec, RS_G_REG, Data);
    WaitForClock(CPURec, 2000);

    -- div 1
    Read(CPURec, RS_G_REG, Data);
    Data := (Data and x"F0") or x"10" or x"00";
    Write(CPURec, RS_G_REG, Data);
    WaitForClock(CPURec, 2000);

    -- div 128
    Read(CPURec, RS_G_REG, Data);
    Data := (Data and x"F0") or x"10" or x"02";
    Write(CPURec, RS_G_REG, Data);
    WaitForClock(CPURec, 2000);

    -- div 256
    Read(CPURec, RS_G_REG, Data);
    Data := (Data and x"F0") or x"10" or x"03";
    Write(CPURec, RS_G_REG, Data);
    WaitForClock(CPURec, 2000);
  end procedure test_08_clock_divider;


begin

  ------------------------------------------------------------
  -- ControlProc : Initialisation et Rapport final
  ------------------------------------------------------------
  ControlProc : process
  begin

    SetTestName("Uart_Transmitter_Test_1");
    UART_SB <= NewID("UART_SB");
    --SetLogEnable(INFO, TRUE);

    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);

    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

--  -- TransmitterProc
--  TransmitterProc : process
--    variable Rv : RandomPType;
--    variable TxData : std_logic_vector(7 downto 0);
--  begin
--
--    Rv.InitSeed(Rv'instance_name);
--    WaitForClock(StreamTxRec, 500);
--
--    wait for 100 us;
--    TxData := X"4F"; Push(UART_SB, TxData); Send(StreamTxRec, TxData); -- 'O'
--    wait for 100 us;
--    TxData := X"53"; Push(UART_SB, TxData); Send(StreamTxRec, TxData); -- 'S'
--    wait for 100 us;
--    TxData := X"56"; Push(UART_SB, TxData); Send(StreamTxRec, TxData); -- 'V'
--    wait for 100 us;
--    TxData := X"56"; Push(UART_SB, TxData); Send(StreamTxRec, TxData); -- 'V'
--    wait for 100 us;
--    TxData := X"4D"; Push(UART_SB, TxData); Send(StreamTxRec, TxData); -- 'M'
--    wait for 100 us;
--    for i in 1 to 10 loop
--      TxData := Rv.RandSlv(8); Push(UART_SB, TxData); Send(StreamTxRec, TxData);
--      wait for 100 us;
--    end loop;
--
--    WaitForBarrier(TestDone);
--    wait;
--  end process TransmitterProc;

  -- ReceiverProc
  ReceiverProc : process
    variable RxData : std_logic_vector(7 downto 0);
  begin

    WaitForClock(StreamRxRec, 2);

    for i in 1 to 100 loop

      Get(StreamRxRec, RxData);
      Check(UART_SB, RxData);
    end loop;

    WaitForBarrier(TestDone);
    wait;
  end process ReceiverProc;


  -- LH5810Proc
  LH5810Proc : process

    variable Data         : std_logic_vector(7 downto 0);
    variable PortData     : std_logic_vector(7 downto 0);
    variable RegData      : std_logic_vector(7 downto 0);

    variable r : integer;

  begin
    RV.InitSeed("tb_seed");

    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    Log("Configure clock divider in div 2 mode", INFO);
    Read(CPURec, RS_G_REG, Data);
    -- Configure S0/SD0 in
    -- G3=0 (internal clock) and G4=0 (clock output)
    Data := (Data and x"E0") or x"10" or x"01";
    Write(CPURec, RS_G_REG, Data);

    test_01_state_after_reset(CPURec);

    test_02_port_A(CPURec, PortsRec);

    test_02_heterogeneous_directions_on_port_A(CPURec, PortsRec);

    test_04_port_B(CPURec, PortsRec);

    test_05_heterogeneous_directions_on_port_B(CPURec, PortsRec);

    test_06_PC_port(CPURec, PortsRec);

    test_07_PC_port_sample_by_P_PHI(CPURec);

    test_08_clock_divider(CPURec);


    Log("Test 10 : Check TX", INFO);
    -- Scénario :
    --   1. Configurer G_REG : ÷2, CL0 output, source interne
    --   2. Écrire 0xA5 dans L (RS=0x6) → lance TX_START
    --   3. Le serial_agent surveille SD0 et CL0
    --   4. Comparer l'octet reconstruit à 0xA5
    --
    -- Format dans le DUT :
    --   TX_START  : premier front montant serial_clk après l'écriture
    --               → tx_state = TX_DATA, tx_bitcnt = 0
    --   TX_DATA   : 8 fronts montants, SD0 = tx_shift(0)
    --               tx_shift décalé droite avec fill '1'
    --               → les bits sortent LSB en premier
    --   TX_STOP1/2: 2 fronts montants supplémentaires, SD0='1'
    --   TX_DONE   : IF[3] (TD) mis à '1'
    -- ============================================================
--        report "--- Test 8 : TX value 0xA5 ---" severity note;

    -- TD is '1' when the transmitter is waiting for a new data
    -- and '0' during transmission
    -- but TD is '0' after reset because no transmission pending
    Read(CPURec, RS_IF_REG, Data);
    AffirmIfEqual(Data(3), '0', "IF[3] not cleared: ");

    -- configure G register
    Data := "000" & -- G[7:5] tP=2.5t tA=11.5t
            "1"   & -- Clock output
            "0"   & -- internal clock
            "100";  -- div 512
    Write(CPURec, RS_G_REG, Data);


    for i in 0 to 5 loop
      Data := RV.RandSlv(0, 255, 8);
      
      Push(UART_SB, Data);
      --Send(StreamTxRec, Data);
      Write(CPURec, RS_L_Reg, Data);
  
      -- wait reception by the monitor
      loop
        Read(CPURec, RS_IF_REG, Data);
        exit when Data(3) = '1'; -- '0' during transmission
      end loop;
      AffirmIfEqual(Data(3), '1', "IF[3] not cleared: ");
  
      wait for 100 us;

    end loop;



    Data := X"A5"; Push(UART_SB, Data); Send(StreamTxRec, Data);
    Write(CPURec, RS_L_Reg, Data);

    -- wait reception by the monitor
    loop
      Read(CPURec, RS_IF_REG, Data);
      exit when Data(3) = '1'; -- '0' during transmission
    end loop;
    AffirmIfEqual(Data(3), '1', "IF[3] not cleared: ");

    wait for 100 us;
    -- send F1 data
    Data := X"F1"; Push(UART_SB, Data); Send(StreamTxRec, Data);
    Write(CPURec, RS_L_Reg, Data);

    -- wait reception by the monitor
    loop
      Read(CPURec, RS_IF_REG, Data);
      exit when Data(3) = '1'; -- '0' during transmission
    end loop;
    AffirmIfEqual(Data(3), '1', "IF[3] not cleared: ");

    wait for 100 us;



--    -- set clock diver to "div 2"
--    Write(CPURec, RS_G_REG, x"11");
--
--    -- Load the value to be transmitted into L_REG
--    -- this clears the TD flag and start the transmission
--    Write(CPURec, RS_L_REG, x"A5");
--
--    -- wait reception by the monitor
--    loop
--      Read(CPURec, RS_IF_REG, Data);
--      exit when Data(3) = '1'; -- '0' during transmission
--    end loop;
--    AffirmIfEqual(Data(3), '1', "IF[3] not cleared: ");

--        wait until rd0 = '1' for 5 ms;
--        wait for 100 us;
--        if rd0 = '1' then
--            check("TX received", rx0, x"A5");
--        else
--            report "[FAIL] TX reception timeout"
--                severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- read TD flag of IF_REG
--        bus_read(RS_IF_REG, rd_val, PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        if rd_val(3) = '1' then
--            report "[PASS] IF[3] cleared (data transmitted)" severity note;
--        else
--            report "[FAIL] IF[3] not cleared, IF=0" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        wait for 1 ms; -- at least 500 us guard time inside serial_monitor module
--
--        report "--- Test 8 : TX value 0xA5 and interrupt ---" severity note;
--        -- enable INT
--        bus_write(RS_MSK_REG, x"08", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        -- TX the value 5A
--        bus_write(RS_L_REG, x"5A", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--
--        wait until rd0 = '1' for 5 ms;
--        wait for 100 us;
--        if rd0 = '1' then
--            check("TX received", rx0, x"5A");
--        else
--            report "[FAIL] TX reception timeout"
--                severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- check the interruption
--        if INT_OUT = '0' then
--            report "[PASS] INT (interruption) assert" severity note;
--        else
--            report "[FAIL] INT (interruption) not asserted" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- read TD flag of IF_REG
--        bus_read(RS_IF_REG, rd_val, PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        if rd_val(3) = '1' then
--            report "[PASS] IF[3] cleared" severity note;
--        else
--            report "[FAIL] IF[3] not cleared, IF=0" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        report "--- Test 9 : reset the LH5810 ---" severity note;
--        wait for 1 ms;
--        freset <= '1';
--        wait until RESET = '0';
--        wait until falling_edge(PHI_OS);
--        wait until falling_edge(PHI_OS);
--
--        -- check values at reset
--        bus_read(RS_DDA_REG, rd_val, PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        check("DDA value", rd_val, x"00");
--        bus_read(RS_DDB_REG, rd_val, PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        check("DDB value", rd_val, x"00");
--        check("PC value", PC, x"00");
--
--
--        report "--- Test 10 : Interrupts ---" severity note;
--
--        -- check interuupts on IRQ and PB7
--        IRQ <= '0';
--        -- remove mask on IF0 and IF1
--        bus_write(RS_MSK_REG, x"03", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        if INT_OUT = '1' then
--            report "[PASS] INT not asserted on IRQ" severity note;
--        else
--            report "[FAIL] INT asserted on IRQ" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        IRQ <= '1';
--        wait until falling_edge(INT_OUT) for 100 us;
--
--        -- check interruption
--        if INT_OUT = '0' then
--            report "[PASS] INT asserted on IRQ" severity note;
--        else
--            report "[FAIL] INT not asserted on IRQ" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- reenable mask
--        PB_PULL(7) <= '0';
--        bus_write(RS_MSK_REG, x"00", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        if INT_OUT = '1' then
--            report "[PASS] INT not asserted on PB7" severity note;
--        else
--            report "[FAIL] INT asserted on PB7" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- configure PB in input
--        bus_write(RS_DDB_REG, x"00", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        -- remove mask on IF0 and IF1
--        bus_write(RS_MSK_REG, x"03", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--
--        -- rising edge on PB7
--        PB_PULL(7) <= '1';
--
--        wait until falling_edge(INT_OUT) for 100 us;
--        if INT_OUT = '0' then
--            report "[PASS] INT asserted on PB7" severity note;
--        else
--            report "[FAIL] INT not asserted on PB7" severity error;
--            err_count := err_count + 1;
--        end if;
--
--        -- reenable mask
--        bus_write(RS_MSK_REG, x"00", PHI_OS, RS, D, RW, CS0, CS1, nCS2);
--        PB_PULL(7) <= 'Z';
















    Write(CPURec, RS_DDA_REG, "01010101", true);

--    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;


end architecture UartTest1;
