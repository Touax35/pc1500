-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- File       : vcCPUBus.vhd
-- Description: Virtual Port model for OSVVM testbench
-- Author     : LioneL@Tchernatins.ky
-- Date       : 
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library osvvm;
context osvvm.OsvvmContext;             -- Alerts and Logs

library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

entity vcPort is
  generic (
    MODEL_ID_NAME : string := ""
  );
  port (
    Clk            : in    std_logic;
    nReset         : in    std_logic;

    PA             : inout std_logic_vector(7 downto 0);
    PB             : inout std_logic_vector(7 downto 0);
    PC             : in    std_logic_vector(7 downto 0);
    TransRec       : inout StreamRecType
  );
end entity vcPort;

architecture Behavioral of vcPort is
  signal ModelID : AlertLogIDType; -- Unique identifier for OSVVM logs and alerts
begin

  ------------------------------------------------------------
  -- Initialization of the VC
  ------------------------------------------------------------
  Initialize : process
  begin
    -- Create a unique ID for logs and alerts
    ModelID <= NewID(IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, "Ports_1"));
    wait;
  end process Initialize;

  ------------------------------------------------------------
  -- Transaction Handler Process
  ------------------------------------------------------------
  TransactionHandler : process
    variable Data      : std_logic_vector(7 downto 0);
    variable Param     : std_logic_vector(1 downto 0);
    variable Expected  : std_logic_vector(7 downto 0);
  begin
    -- Initialize interface signals
    TransRec.Ack <= 0;
    PA           <= (others => 'Z');
    PB           <= (others => 'Z');

    loop
      -- Wait for a transaction request from TestCtrl (GET or CHECK)
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);

      case TransRec.Operation is

        ------------------------------------------------------
        -- GET Transaction: Read data from port and return it
        ------------------------------------------------------
        when GET =>
          case TransRec.ParamToModel is
            when "00" =>
              Data := PA;
            when "01" =>
              Data := PB;
            when "10" =>
              Data := PC;
            when others =>
              Data := (others => '0'); -- Use '0' but probably better to set to 'X'
          end case;

          -- Return data to TestCtrl via the record
          TransRec.DataFromModel <= SafeResize(Data, TransRec.DataFromModel'length);
          Log(ModelID, "Port: " & to_hxstring(Data), INFO);

        ------------------------------------------------------
        -- CHECK Transaction: Compare received data with expected value
        ------------------------------------------------------
        when CHECK =>
          Expected := SafeResize(TransRec.DataToModel, Expected'length);

          case TransRec.ParamToModel is
            when "00" =>
              Data := PA;
            when "01" =>
              Data := PB;
            when "10" =>
              Data := PC;
            when others =>
              Data := (others => '0'); -- Use '0' but probably better to set to 'X'
          end case;

          AffirmIfEqual(ModelID, Data, Expected, "UART Check Data: ");

--        when SEND =>
--          case TransRec.ParamFromModel is 
--          when "00" =>
--            PA <= Data;
--          when "01" =>
--            PB <= Data;
--          when others =>
--          end case;

        ------------------------------------------------------
        -- WAIT_FOR_CLOCK Transaction
        ------------------------------------------------------
        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        ------------------------------------------------------
        -- Unsupported Operation
        ------------------------------------------------------
        when others =>
          Alert(ModelID, "Unsupported transaction operation: " & to_string(TransRec.Operation), FAILURE);
      end case;
    end loop;
  end process;

end architecture Behavioral;