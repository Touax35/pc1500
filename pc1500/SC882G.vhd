-- SPDX-License-Identifier: GPL-3.0-or-later
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity SC882G is
    port (
        -- S
        -- LCD column control
        S : out std_logic_vector(40 downto 1);
        -- VA, VB: LCD backplate power supply inputs.
        VA : in std_logic;
        VB : in std_logic;
        -- DISP
        -- LCD on/off control signal output which can be set or reset by means of instruction.
        DIS : in std_logic;
        -- HA
        -- CPU internal divider output pin.
        -- It is used for the basic clock that drives the LCD that connected with HIN and the segment signal generating LSI.
        HA : in std_logic;
        -- DIO
        -- data bus
        DIO : inout std_logic_vector(4 downto 1);
        RW : in std_logic;
        CE : in std_logic;
        -- B
        -- Address bus
        B : in std_logic_vector(8 downto 1)
    );
end entity SC882G;

architecture SC882G_arch of SC882G is

    -- Define memory storage: 40 words, each 4 bits wide
    type memory_array is array (0 to 39) of std_logic_vector(3 downto 0);

    -- Initialize RAM with zeros
    signal RAM : memory_array := (others => (others => '0'));

begin

    -- Write Logic: Asynchronous write based on CE and RW
    process(CE, RW, B, DIO) 
    begin
        if (CE = '0' and RW = '0') then
            RAM(to_integer(unsigned(B))) <= DIO;
        end if;
    end process;

    -- Read Logic: Drives the IO bus only when Chip is selected and Write is inactive (RW=1)
    DIO <= RAM(to_integer(unsigned(B))) when (CE = '0' and RW = '1') 
          else (others => 'Z');

end architecture SC882G_arch;
