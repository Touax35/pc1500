-------------------------------------------------------------------------------
-- File       : vcLH5810Pins.vhd
-- Description: Virtual pin model for the LH5810 testbench. Observes the DUT
--              pins that the tests read, drives the external inputs that the
--              tests set (IRQ and the port pull-ups), and runs the pin
--              monitors that the tests need (PC changes while PΦ is high,
--              CL0 toggles). Replaces the Obs_* / Drv_* ports of
--              TestCtrl_LH5810.
-- Author     : LioneL@Tchernatins.ky
-- Date       :
--
-- Transaction encoding (StreamRecType, 32-bit data, 4-bit parameter):
--   GET   : ParamToModel selects the value (see GET_* below). The result is
--           returned in DataFromModel. Pin values are raw (may be 'H' or 'Z').
--   CHECK : ParamToModel selects a pin. Compares the pin, read with to_x01,
--           with DataToModel(7 downto 0).
--   SEND  : ParamToModel selects the target (see SEND_* below), DataToModel
--           gives the value.
--   WAIT_FOR_CLOCK : waits on Clk.
--
-- Monitor counts are relative to the last SEND_CLEAR_MON.
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library osvvm;
context osvvm.OsvvmContext;              -- Alerts and logs

library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

entity vcLH5810Pins is
  generic (
    MODEL_ID_NAME : string := ""
  );
  port (
    Clk      : in    std_logic;
    nResetCtl : out  std_logic := '1';     -- reset control, ANDed with the power-on reset in tbLH5810

    -- Observed DUT pins (read only)
    D        : in    std_logic_vector(7 downto 0);
    PA       : in    std_logic_vector(7 downto 0);
    PB       : in    std_logic_vector(7 downto 0);
    PC       : in    std_logic_vector(7 downto 0);
    SD0      : in    std_logic;
    CL0      : in    std_logic;
    P_PHI    : in    std_logic;

    -- Driven external inputs
    IRQ      : out   std_logic := '0';
    PA_PULL  : out   std_logic_vector(7 downto 0) := (others => 'H');
    PB_PULL  : out   std_logic_vector(7 downto 0) := (others => 'H');

    TransRec : inout StreamRecType
  );
end entity vcLH5810Pins;

architecture Behavioral of vcLH5810Pins is
  signal ModelID : AlertLogIDType;

  -- Pin selectors (GET and CHECK)
  constant GET_D       : integer := 0;
  constant GET_PA      : integer := 1;
  constant GET_PB      : integer := 2;
  constant GET_PC      : integer := 3;
  constant GET_SD0     : integer := 4;
  constant GET_CL0     : integer := 5;
  constant GET_P_PHI   : integer := 6;
  -- Monitor queries (GET)
  constant GET_PHI_VIOL    : integer := 8;   -- PC changes while PΦ high
  constant GET_CL0_TOGGLES : integer := 9;   -- CL0 transitions
  constant GET_CL0_LAST_NS : integer := 10;  -- simulation time of the last CL0 transition, in ns

  -- Drive and control targets (SEND)
  constant SEND_IRQ      : integer := 0;
  constant SEND_PA_PULL  : integer := 1;
  constant SEND_PB_PULL  : integer := 2;
  constant SEND_MON_PHI  : integer := 3;     -- DataToModel(0) = 1 enables the PC-while-PΦ monitor
  constant SEND_CLEAR    : integer := 4;     -- restart the monitor counts
  constant SEND_SAMPLE   : integer := 5;     -- DataToModel = ns after the clock edge at which pins are sampled
  constant SEND_RESET    : integer := 6;     -- DataToModel = ΦOS cycles to hold nResetCtl low

  -- Monitor state, written only by MonitorProc
  signal PhiMonEn  : std_logic := '0';
  signal PhiViol   : natural := 0;
  signal Cl0Toggle : natural := 0;
  signal Cl0LastNs : natural := 0;

  -- Returns the raw value of the pin selected by Sel, in bit 0 for single-bit pins
  function ReadPin(
    Sel    : integer;
    D_v    : std_logic_vector(7 downto 0);
    PA_v   : std_logic_vector(7 downto 0);
    PB_v   : std_logic_vector(7 downto 0);
    PC_v   : std_logic_vector(7 downto 0);
    SD0_v  : std_logic;
    CL0_v  : std_logic;
    PHI_v  : std_logic
  ) return std_logic_vector is
    variable Result : std_logic_vector(7 downto 0) := (others => '0');
  begin
    case Sel is
      when GET_D     => Result := D_v;
      when GET_PA    => Result := PA_v;
      when GET_PB    => Result := PB_v;
      when GET_PC    => Result := PC_v;
      when GET_SD0   => Result(0) := SD0_v;
      when GET_CL0   => Result(0) := CL0_v;
      when GET_P_PHI => Result(0) := PHI_v;
      when others    => null;
    end case;
    return Result;
  end function ReadPin;

begin

  ------------------------------------------------------------
  -- Initialization of the VC
  ------------------------------------------------------------
  Initialize : process
  begin
    ModelID <= NewID(IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, "LH5810Pins_1"));
    wait;
  end process Initialize;

  ------------------------------------------------------------
  -- Pin monitors
  -- PC changes while PΦ is high, and CL0 transitions with their time.
  ------------------------------------------------------------
  MonitorProc : process
  begin
    wait on PC, CL0;
    if PC'event and PhiMonEn = '1' and P_PHI = '1' then
      PhiViol <= PhiViol + 1;
    end if;
    if CL0'event then
      Cl0Toggle <= Cl0Toggle + 1;
      Cl0LastNs <= integer(now / 1 ns);
    end if;
  end process MonitorProc;

  ------------------------------------------------------------
  -- Transaction Handler Process
  ------------------------------------------------------------
  TransactionHandler : process
    variable Sel        : integer;
    variable Observed   : std_logic_vector(7 downto 0);
    variable Expected   : std_logic_vector(7 downto 0);
    variable Value      : std_logic_vector(31 downto 0);
    variable BasePhi    : natural := 0;   -- monitor counts at the last SEND_CLEAR
    variable BaseToggle : natural := 0;
    variable SampleNs   : natural := 0;   -- pins are sampled this long after the clock edge
  begin
    TransRec.Ack <= 0;
    IRQ     <= '0';
    PA_PULL <= (others => 'H');
    PB_PULL <= (others => 'H');
    PhiMonEn <= '0';

    loop
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);

      case TransRec.Operation is

        ------------------------------------------------------
        -- GET: pin value or monitor query
        ------------------------------------------------------
        when GET =>
          Sel := to_integer(unsigned(TransRec.ParamToModel));
          case Sel is
            when GET_PHI_VIOL =>
              Value := std_logic_vector(to_unsigned(PhiViol - BasePhi, 32));
            when GET_CL0_TOGGLES =>
              Value := std_logic_vector(to_unsigned(Cl0Toggle - BaseToggle, 32));
            when GET_CL0_LAST_NS =>
              Value := std_logic_vector(to_unsigned(Cl0LastNs, 32));
            when others =>
              wait for SampleNs * 1 ns;
              Observed := ReadPin(Sel, D, PA, PB, PC, SD0, CL0, P_PHI);
              Value := SafeResize(Observed, 32);
          end case;
          TransRec.DataFromModel <= SafeResize(Value, 32);

        ------------------------------------------------------
        -- CHECK: compare a pin, read with to_x01, to the expected value
        ------------------------------------------------------
        when CHECK =>
          Sel := to_integer(unsigned(TransRec.ParamToModel));
          Expected := SafeResize(TransRec.DataToModel, 8);
          wait for SampleNs * 1 ns;
          Observed := to_x01(ReadPin(Sel, D, PA, PB, PC, SD0, CL0, P_PHI));
          AffirmIfEqual(ModelID, Observed, Expected, "LH5810 pin " & integer'image(Sel) & " check: ");

        ------------------------------------------------------
        -- SEND: drive an input or set a monitor control
        ------------------------------------------------------
        when SEND =>
          Sel := to_integer(unsigned(TransRec.ParamToModel));
          Expected := SafeResize(TransRec.DataToModel, 8);
          case Sel is
            when SEND_IRQ     => IRQ     <= Expected(0);
            when SEND_PA_PULL => PA_PULL <= Expected;
            when SEND_PB_PULL => PB_PULL <= Expected;
            when SEND_MON_PHI => PhiMonEn <= TransRec.DataToModel(0);
            when SEND_CLEAR   =>
              BasePhi    := PhiViol;
              BaseToggle := Cl0Toggle;
            when SEND_SAMPLE  =>
              SampleNs := to_integer(unsigned(TransRec.DataToModel(15 downto 0)));
            when SEND_RESET   =>
              -- Hold the reset for the given number of clock cycles, then release it
              nResetCtl <= '0';
              WaitForClock(Clk, to_integer(unsigned(TransRec.DataToModel(7 downto 0))));
              nResetCtl <= '1';
            when others       =>
              Alert(ModelID, "Unknown SEND target: " & integer'image(Sel), FAILURE);
          end case;

        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        when others =>
          Alert(ModelID, "Unsupported transaction operation: " & to_string(TransRec.Operation), FAILURE);
      end case;
    end loop;
  end process TransactionHandler;

end architecture Behavioral;
