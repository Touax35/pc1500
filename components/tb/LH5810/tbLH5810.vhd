-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- File       : tbLH5810.vhd
-- Description: Testbench for LH5810 microcontroller
-- Author     : lioenl@tchernatins.ky
-- Date       : 2026-08-23
-------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library OSVVM;
context osvvm.OsvvmContext;
library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

library LH5810;

entity tbLH5810 is
  generic (
    SEED : integer := 0   -- random seed variant, set by run_tests.sh -s
  );
end entity;

architecture TestHarness of tbLH5810 is

  -- Transaction signals
  signal StreamTxRec : StreamRecType(
    DataToModel(7 downto 0), DataFromModel(7 downto 0),
    ParamToModel(1 downto 0), ParamFromModel(0 downto 0)
  );
  signal StreamRxRec : StreamRecType(
    DataToModel(7 downto 0), DataFromModel(7 downto 0),
    ParamToModel(0 downto 0), ParamFromModel(0 downto 0)
  );
  signal CPURec : AddressBusRecType(
    Address(16 downto 0),
    DataToModel(7 downto 0), DataFromModel(7 downto 0)
  );
  signal PortsRec : StreamRecType(
    DataToModel(7 downto 0), DataFromModel(7 downto 0),
    ParamToModel(1 downto 0), ParamFromModel(1 downto 0)
  );
  -- Pin model (vcLH5810Pins): 32-bit data, 4-bit selector
  signal PinsRec : StreamRecType(
    DataToModel(31 downto 0), DataFromModel(31 downto 0),
    ParamToModel(3 downto 0), ParamFromModel(0 downto 0)
  );

  signal Clk, nReset : std_logic;
  signal nResetInit  : std_logic;             -- power-on reset (CreateReset)
  signal nResetCtl   : std_logic := '1';      -- reset control, driven by vcLH5810Pins

  -- CPU signals
  -- Signals to/from the DUT
  -- Pull-up on bidirectional ports
  -- Necessary to simulate high-impedance state (floating input)
  -- When the DUT does not drive the pin, the testbench receives 'H' = pull-up
  -- Also used to inject a known value in read mode
  signal PA_PULL  : std_logic_vector(7 downto 0) := (others => 'H');
  signal PB_PULL  : std_logic_vector(7 downto 0) := (others => 'H');
  signal PA       : std_logic_vector(7 downto 0);
  signal PB       : std_logic_vector(7 downto 0);
  signal PC       : std_logic_vector(7 downto 0);
  signal P_PHI    : std_logic := '1';

  signal D        : std_logic_vector(7 downto 0) := (others => 'Z');
  signal CS0      : std_logic := '0';
  signal CS1      : std_logic := '0';
  signal nCS2     : std_logic := '1';
  signal RS       : std_logic_vector(3 downto 0) := (others => '0');
  signal RW       : std_logic := '1';   -- '1' = read, '0' = write

  signal ME0      : std_logic := '0';
  signal ME1      : std_logic := '0';
  signal W0       : std_logic := '0';
  signal W1       : std_logic := '0';
  -- ME/W from the CPU bus VC, and from the test controller (W1 W0 ME1 ME0)
  signal ME0_vc, ME1_vc, W0_vc, W1_vc : std_logic := '0';
  signal MemDrv   : std_logic_vector(3 downto 0) := (others => '0');
  signal DME0     : std_logic;
  signal DME1     : std_logic;
  signal WAIT_OUT : std_logic;
  signal INT_OUT  : std_logic;
  signal IRQ      : std_logic := '0';
  signal LC       : std_logic := '0';

  -- UART signals
  signal SD0      : std_logic := 'Z'; -- UART0 is inout
  signal CL0      : std_logic := 'Z';
  signal SD1      : std_logic; -- UART1 is input only
  signal CL1      : std_logic;

  component vcUartTX
    port (
      Clk         : in    std_logic;
      nReset      : in    std_logic;
      SD          : inout std_logic;
      CL          : inout std_logic;
      TransRec    : inout StreamRecType
    );
  end component;

  component vcUartRx
    generic (
      MODEL_ID_NAME  : string := "RX";
      BAUD_PERIOD    : time   := 8.68 us; -- 115200 bauds
      SAMPLE_POINT   : real   := 0.5      -- sample point (middle bit)
    );
    port (
      Clk         : in  std_logic;
      nReset      : in  std_logic;
      SD          : inout std_logic;
      CL          : inout std_logic;
      TransRec    : inout StreamRecType
    );
  end component;

  component vcCPUBus
    generic (
      MODEL_ID_NAME    : string := "";
      BASE_ADDRESS     : std_logic_vector(16 downto 0) := (others => '0');
      DEFAULT_DELAY    : time   := 1 ns;
      tpd_Clk_Address  : time   := 1 ns;
      tpd_Clk_Write    : time   := 1 ns;
      tpd_Clk_oData    : time   := 1 ns
    );
    port (
      clk         : in    std_logic;
      nReset      : in    std_logic;
      CS0         : out   std_logic;
      CS1         : out   std_logic;
      nCS2        : out   std_logic;
      RS          : out   std_logic_vector(3 downto 0);
      D           : inout std_logic_vector(7 downto 0);
      RW          : out   std_logic;
      ME0         : out   std_logic;
      ME1         : out   std_logic;
      DME0        : in    std_logic;
      DME1        : in    std_logic;
      W0          : out   std_logic;
      W1          : out   std_logic;
      P_PHI       : out   std_logic;
      WAIT_OUT    : in    std_logic;
      TransRec    : inout AddressBusRecType
    );
  end component;

  component vcPort
    generic (
      MODEL_ID_NAME  : string := ""
    );
    port (
      Clk         : in    std_logic;
      nReset      : in    std_logic;
      PA          : inout std_logic_vector(7 downto 0);
      PB          : inout std_logic_vector(7 downto 0);
      PC          : in    std_logic_vector(7 downto 0);
      TransRec    : inout StreamRecType
    );
  end component;

  component TestCtrl_LH5810
    generic (
      SEED : integer := 0
    );
    port (
      nReset      : in    std_logic;
      StreamRxRec : inout StreamRecType;
      StreamTxRec : inout StreamRecType;
      CPURec      : inout AddressBusRecType;
      PortsRec    : inout StreamRecType;
      PinsRec     : inout StreamRecType;
      SD0Obs      : in    std_logic;
      CL0Obs      : in    std_logic;
      PhiObs      : in    std_logic := '0';
      WaitObs     : in    std_logic := '0';
      DME0Obs     : in    std_logic := '0';
      DME1Obs     : in    std_logic := '0';
      MemDrv      : out   std_logic_vector(3 downto 0) := (others => '0')
    );
  end component;

  component vcLH5810Pins
    generic (
      MODEL_ID_NAME : string := ""
    );
    port (
      Clk         : in    std_logic;
      nResetCtl   : out   std_logic;
      D           : in    std_logic_vector(7 downto 0);
      PA          : in    std_logic_vector(7 downto 0);
      PB          : in    std_logic_vector(7 downto 0);
      PC          : in    std_logic_vector(7 downto 0);
      SD0         : in    std_logic;
      CL0         : in    std_logic;
      CL0Src      : out   std_logic;
      P_PHI       : in    std_logic;
      INT_OUT     : in    std_logic;
      IRQ         : out   std_logic;
      PA_PULL     : out   std_logic_vector(7 downto 0);
      PB_PULL     : out   std_logic_vector(7 downto 0);
      TransRec    : inout StreamRecType
    );
  end component;

begin

  -- Clock and reset generation
  osvvm.ClockResetPkg.CreateClock(Clk, 10 ns);
  osvvm.ClockResetPkg.CreateReset(nResetInit, '0', Clk, 50 ns, 2 ns);
  -- nReset is low during the power-on reset or while a test holds nResetCtl low
  nReset <= nResetInit and nResetCtl;

  -- UART Transmitter Virtual Component
  UartTransmitter_VC : vcUartTX
    port map (
      Clk       => Clk,
      nReset    => nReset,
      SD        => SD1,
      CL        => CL1,
      TransRec  => StreamTxRec
    );

  -- UART Receiver Virtual Component
  UartReceiver_VC : vcUartRx
    generic map (
      MODEL_ID_NAME  => "uart_RX"
    )
    port map (
      Clk       => Clk,
      nReset    => nReset,
      SD        => SD0,
      CL        => CL0,
      TransRec  => StreamRxRec
    );

  -- Port Virtual Component
  Ports_VC : vcPort
    port map (
      Clk       => Clk,
      nReset    => nReset,
      PA        => PA,
      PB        => PB,
      PC        => PC,
      TransRec  => PortsRec
    );

  -- CPU Bus Virtual Component
  LH5810Controller_VC : vcCPUBus
    generic map (
      MODEL_ID_NAME => "LH5810Controller_VC",
      BASE_ADDRESS  => (others => '0')
    )
    port map (
      Clk       => Clk,
      nReset    => nReset,
      D         => D,
      CS0       => CS0,
      CS1       => CS1,
      nCS2      => nCS2,
      RS        => RS,
      RW        => RW,
      ME0       => ME0_vc,
      ME1       => ME1_vc,
      W0        => W0_vc,
      W1        => W1_vc,
      DME0      => DME0,
      DME1      => DME1,
      P_PHI     => P_PHI,
      WAIT_OUT  => WAIT_OUT,
      TransRec  => CPURec
    );

  -- ME and W at the DUT: the CPU bus VC or the test controller
  ME0 <= ME0_vc or MemDrv(0);
  ME1 <= ME1_vc or MemDrv(1);
  W0  <= W0_vc  or MemDrv(2);
  W1  <= W1_vc  or MemDrv(3);

  -- Device Under Test (DUT)
  DUT : entity work.LH5810(RTL)
    port map (
      PHI_OS    => Clk,
      RESET     => not(nReset),
      PA        => PA,
      PB        => PB,
      PC        => PC,
      P_PHI     => P_PHI,
      D         => D,
      CS0       => CS0,
      CS1       => CS1,
      nCS2      => nCS2,
      RS        => RS,
      RW        => RW,
      ME0       => ME0,
      ME1       => ME1,
      W0        => W0,
      W1        => W1,
      DME0      => DME0,
      DME1      => DME1,
      WAIT_OUT  => WAIT_OUT,
      INT_OUT   => INT_OUT,
      IRQ       => IRQ,
      CL0       => CL0,
      SD0       => SD0,
      CL1       => CL1,
      SD1       => SD1,
      LC        => LC
    );

  -- ==============================================================
  -- PA and PB Pull-up
  -- ==============================================================
  PA <= PA_PULL;
  PB <= PB_PULL;

  -- Pin Virtual Component: observes the DUT pins, drives IRQ and the pull-ups,
  -- and runs the pin monitors (PC while PΦ high, CL0 toggles)
  Pins_VC : vcLH5810Pins
    generic map (
      MODEL_ID_NAME => "LH5810Pins_VC"
    )
    port map (
      Clk       => Clk,
      nResetCtl => nResetCtl,
      D         => D,
      PA        => PA,
      PB        => PB,
      PC        => PC,
      SD0       => SD0,
      CL0       => CL0,
      P_PHI     => P_PHI,
      INT_OUT   => INT_OUT,
      CL0Src    => CL0,
      IRQ       => IRQ,
      PA_PULL   => PA_PULL,
      PB_PULL   => PB_PULL,
      TransRec  => PinsRec
    );

  -- Test Controller
  TestCtrl_1 : TestCtrl_LH5810
    generic map (
      SEED => SEED
    )
    port map (
      nReset      => nReset,
      StreamRxRec => StreamRxRec,
      StreamTxRec => StreamTxRec,
      CPURec      => CPURec,
      PortsRec    => PortsRec,
      PinsRec     => PinsRec,
      SD0Obs      => SD0,
      CL0Obs      => CL0,
      PhiObs      => Clk,
      WaitObs     => WAIT_OUT,
      DME0Obs     => DME0,
      DME1Obs     => DME1,
      MemDrv      => MemDrv
    );

end architecture TestHarness;
