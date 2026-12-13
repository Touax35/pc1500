-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- File       : vcCPUBus.vhd
-- Description: Virtual UART receiver for OSVVM testbench
-- Author     : LioneL@Tchernatins.ky
-- Date       : 
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library osvvm;
context osvvm.OsvvmContext;            -- Alerts and Logs

library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

entity vcUartRx is
  generic (
    MODEL_ID_NAME   : string := "";
    BAUD_PERIOD    : time   := 8.68 us; -- 115200 bauds
    SAMPLE_POINT   : real   := 0.5      -- sample point (middle of bit)
  );
  port (
    Clk           : in    std_logic;
    nReset        : in    std_logic;

    SD            : in    std_logic;
    CL            : in    std_logic;
    TransRec      : inout StreamRecType
  );
end entity vcUartRx;

architecture Behavioral of vcUartRx is
  signal ModelID : AlertLogIDType; -- Unique ID for OSVVM logs and alerts [1]
begin

  ------------------------------------------------------------
  -- Initialization Process
  ------------------------------------------------------------
  Initialize : process
  begin
    -- Create a unique identifier for logs and alerts [1, 3]
    ModelID <= NewID(IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, "UartRx_1"));
    wait;
  end process Initialize;

  ------------------------------------------------------------
  -- Transaction Handler Process
  ------------------------------------------------------------
  TransactionHandler : process
    variable Data      : std_logic_vector(7 downto 0);
    variable Expected  : std_logic_vector(7 downto 0);
  begin
    -- Initialize transaction interface state
    TransRec.Ack <= 0;

    loop
      -- Wait for a transaction request (GET or CHECK) from TestCtrl [1, 4]
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);

      case TransRec.Operation is
        when GET =>
          -- Wait for start bit detection on falling edge of SD with CL high
          wait until falling_edge(SD) and CL = '1';
          -- Wait for stop bit detection (rising edge of CL while SD low)
          wait until rising_edge(CL) and SD = '0';

          -- Sample data bits
          for i in 0 to 7 loop
            wait until falling_edge(CL);
            Data(i) := SD;
            wait until rising_edge(CL);
          end loop;

          -- Output received data
          TransRec.DataFromModel <= SafeResize(Data, TransRec.DataFromModel'length);
          Log(ModelID, "UART Received: " & to_hxstring(Data), INFO);

        when CHECK =>
          Expected := SafeResize(TransRec.DataToModel, Expected'length);

          -- Wait for start bit detection
          wait until falling_edge(SD) and CL = '1';
          -- Wait for stop bit detection
          wait until rising_edge(CL) and SD = '0';

          -- Sample data bits
          for i in 0 to 7 loop
            wait until falling_edge(CL);
            Data(i) := SD;
            wait until rising_edge(CL);
          end loop;

          -- Compare received data with expected value
          AffirmIfEqual(ModelID, Data, Expected, "UART Check Data: ");

        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        when others =>
          Alert(ModelID, "Unsupported transaction operation: " & to_string(TransRec.Operation), FAILURE);
      end case;
    end loop;
  end process;

end architecture Behavioral;