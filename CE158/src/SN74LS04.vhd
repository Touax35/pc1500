-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SN74LS04 / sim
-- File                : T5810/CE158/src/SN74LS04.vhd
-- Purpose             : SIMULATION MODEL of the TI SN74LS04, hex inverter (TTL).
-- Documentation       : T5810/CE158/doc/CE158_connections.md
--
-- POWERED = '0' (supply below about 4.5 V) drives every output low: an unpowered
-- TTL output does not drive high. An open input ('Z') reads as high, as a TTL
-- input does; 'H' (pull-up) and 'L' read as 1 and 0.
-- Pins: 1A=1/1Y=2, 2A=3/2Y=4, 3A=5/3Y=6, 4A=9/4Y=8, 5A=11/5Y=10, 6A=13/6Y=12.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity SN74LS04 is
    generic (TPD : time := 10 ns);
    port (
        POWERED : in  std_logic;
        A       : in  std_logic_vector(1 to 6);
        Y       : out std_logic_vector(1 to 6)
    );
end entity SN74LS04;

architecture sim of SN74LS04 is
    function ttl_in (s : std_logic) return std_logic is
    begin
        case s is
            when '0' | 'L' => return '0';
            when '1' | 'H' | 'Z' => return '1';   -- floating TTL input = high
            when others => return 'X';
        end case;
    end function;
begin
    g : for i in 1 to 6 generate
        Y(i) <= (not ttl_in(A(i))) after TPD when POWERED = '1' else '0' after TPD;
    end generate;
end architecture sim;
