-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H368 / sim
-- File                : T5810/CE158/src/TC40H368.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H368, hex inverting
--                       buffer with 3-state outputs (74HC368 function).
-- Documentation       : T5810/CE158/doc/CE158_connections.md
--
-- Buffers 1 to 4 are enabled by G1_n (pin 1), buffers 5 and 6 by G2_n (pin 15).
-- Pins: 1A=2/1Y=3, 2A=4/2Y=5, 3A=6/3Y=7, 4A=10/4Y=9, 5A=12/5Y=11, 6A=14/6Y=13.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H368 is
    generic (TPD : time := 12 ns);
    port (
        G1_n : in  std_logic;                     -- enables buffers 1-4
        G2_n : in  std_logic;                     -- enables buffers 5-6
        A    : in  std_logic_vector(1 to 6);
        Y    : out std_logic_vector(1 to 6)
    );
end entity TC40H368;

architecture sim of TC40H368 is
begin
    g : for i in 1 to 6 generate
        constant LOW_GROUP : boolean := i <= 4;
    begin
        lo : if LOW_GROUP generate
            Y(i) <= not To_X01(A(i)) after TPD when G1_n = '0' else 'Z' after TPD;
        end generate;
        hi : if not LOW_GROUP generate
            Y(i) <= not To_X01(A(i)) after TPD when G2_n = '0' else 'Z' after TPD;
        end generate;
    end generate;
end architecture sim;
