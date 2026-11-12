-------------------------------------------------------------------------------
-- File       : vcCPUBus.vhd
-- Description: Virtual UART transmitter for OSVVM testbench
-- Author     : LioneL@Tchernatins.ky
-- Date       : 
-------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library osvvm;
context osvvm.OsvvmContext; -- Alerts and logs

library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

entity vcUartTX is
  generic (
    MODEL_ID_NAME : string := "";
    BAUD_PERIOD   : time   := 8.68 us -- 115200 bauds
  );
  port (
    Clk       : in  std_logic;
    nReset    : in  std_logic;
    SD        : out std_logic; -- Serial Data
    CL        : out std_logic; -- Serial Clock
    TransRec  : inout StreamRecType
  );
end entity vcUartTX;

architecture Behavioral of vcUartTX is
  signal ModelID : AlertLogIDType;
begin

  ModelID <= NewID(IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, "UartTx_1"));

  -- UART waveform reference:
  -- https://wavedrom.com/editor.html?%7B%20signal%3A%20%5B%0A%20%20%7B%20name%3A%20%22baud%22%2C%20wave%3A%20%22p....%22%2C%20period%3A%204%20%7D%2C%0A%20%20%7B%20name%3A%20%22CL%22%2C%20%20%20wave%3A%20%2201.0.1.0.1.0.1.0.1.0%22%20%7D%2C%0A%20%20%7B%20name%3A%20%22SD%22%2C%20%20%20wave%3A%20%221.0...2...2...2...2.%22%20%7D%2C%0A%5D%20%7D%0A

  TransactionHandler : process
    variable Data : std_logic_vector(7 downto 0);
  begin
    -- Idle state
    SD <= '1';
    CL <= '0';

    loop
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);

      case TransRec.Operation is
        when SEND =>
          Data := SafeResize(TransRec.DataToModel, Data'length);

          CL <= '1';
          wait for BAUD_PERIOD/4;

          -- Start bit
          SD <= '0';
          wait for BAUD_PERIOD / 4;
          CL <= '0';
          wait for BAUD_PERIOD / 4;
          wait for BAUD_PERIOD / 4;

          -- 8 data bits
          for i in 0 to 7 loop
            CL <= '1';
            wait for BAUD_PERIOD / 4;
            SD <= Data(i);
            wait for BAUD_PERIOD / 4;
            CL <= '0';
            wait for BAUD_PERIOD / 4;
            wait for BAUD_PERIOD / 4;
          end loop;

          -- Stop bit
          CL <= '1';
          wait for BAUD_PERIOD / 4;
          SD <= '1';
          wait for BAUD_PERIOD / 4;
          CL <= '0';
          wait for BAUD_PERIOD / 4;
          wait for BAUD_PERIOD / 4;

          Log(ModelID, "UART sent: " & to_hxstring(Data), INFO);

        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        when others =>
          Alert(ModelID, "Unsupported transaction", FAILURE);
      end case;
    end loop;
  end process;

end architecture Behavioral;