-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- File       : vcUartTX.vhd
-- Description: Virtual UART transmitter for OSVVM testbench
-- Author     : LioneL@Tchernatins.ky
-- Date       : 
--
-- SEND transmits one frame: start bit, eight data bits (LSB first), one stop
-- bit. Each bit cell is four quarter periods: CL rises at the start of the
-- cell, SD takes the cell's value one quarter later, CL falls at half cell.
-- The CL rising edge that opens cell k+1 therefore sees the value of cell k.
--
-- The Param argument of Send selects a mode (ParamToModel, 2 bits). A Send
-- without Param leaves ParamToModel at '-', which is the normal frame.
--   "00" normal frame
--   "01" glitch frame: each data bit is inverted from 5 ns before to 15 ns
--        after its CL falling edge. A receiver that samples on the falling
--        edge reads the inverted byte; one that samples on the rising edge
--        reads the byte. The start and stop cells are not glitched.
--   "10" idle clocks: ten CL cycles with SD held at '1' (no start bit).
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

  -- Glitch frame: SD is inverted from GLITCH_BEFORE before the CL falling
  -- edge to GLITCH_AFTER after it. The DUT clock period is 10 ns, so the
  -- 15 ns after the edge always cover the DUT's sample of a falling edge.
  constant GLITCH_BEFORE : time := 5 ns;
  constant GLITCH_AFTER  : time := 15 ns;
begin

  ModelID <= NewID(IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, "UartTx_1"));

  -- UART waveform reference:
  -- https://wavedrom.com/editor.html?%7B%20signal%3A%20%5B%0A%20%20%7B%20name%3A%20%22baud%22%2C%20wave%3A%20%22p....%22%2C%20period%3A%204%20%7D%2C%0A%20%20%7B%20name%3A%20%22CL%22%2C%20%20%20wave%3A%20%2201.0.1.0.1.0.1.0.1.0%22%20%7D%2C%0A%20%20%7B%20name%3A%20%22SD%22%2C%20%20%20wave%3A%20%221.0...2...2...2...2.%22%20%7D%2C%0A%5D%20%7D%0A

  TransactionHandler : process
    variable Data   : std_logic_vector(7 downto 0);
    variable Glitch : boolean;
    variable Idle   : boolean;
  begin
    -- Idle state
    SD <= '1';
    CL <= '0';

    loop
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);

      case TransRec.Operation is
        when SEND =>
          Data   := SafeResize(TransRec.DataToModel, Data'length);
          Glitch := TransRec.ParamToModel(0) = '1';
          Idle   := TransRec.ParamToModel(1) = '1';

          if Idle then
            -- Ten clock cycles, SD stays at '1'
            for i in 0 to 9 loop
              CL <= '1';
              wait for BAUD_PERIOD / 2;
              CL <= '0';
              wait for BAUD_PERIOD / 2;
            end loop;
          else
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
              if Glitch then
                wait for BAUD_PERIOD / 4 - GLITCH_BEFORE;
                SD <= not Data(i);
                wait for GLITCH_BEFORE;
                CL <= '0';
                wait for GLITCH_AFTER;
                SD <= Data(i);
                wait for BAUD_PERIOD / 4 - GLITCH_AFTER;
              else
                wait for BAUD_PERIOD / 4;
                CL <= '0';
                wait for BAUD_PERIOD / 4;
              end if;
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
          end if;

          Log(ModelID, "UART sent: " & to_hxstring(Data), INFO);

        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        when others =>
          Alert(ModelID, "Unsupported transaction", FAILURE);
      end case;
    end loop;
  end process;

end architecture Behavioral;