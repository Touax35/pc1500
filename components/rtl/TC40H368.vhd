-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H368 / rtl
-- File                : components/rtl/TC40H368.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H368, hex inverting
--                       buffer with 3-state outputs (74HC368 function).
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- Buffers 1 to 4 are enabled by G1_n (pin 1), buffers 5 and 6 by G2_n (pin 15).
-- Pins: 1A=2/1Y=3, 2A=4/2Y=5, 3A=6/3Y=7, 4A=10/4Y=9, 5A=12/5Y=11, 6A=14/6Y=13.
-- Y(i) = not A(i) when enabled, 'Z' otherwise. No delays, no X handling.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H368 is
    port (
        G1_n : in  std_logic;                     -- enables buffers 1-4, active low
        G2_n : in  std_logic;                     -- enables buffers 5-6, active low
        A    : in  std_logic_vector(1 to 6);      -- buffer inputs
        Y    : out std_logic_vector(1 to 6)       -- inverted inputs, 'Z' when disabled
    );
end entity TC40H368;

architecture rtl of TC40H368 is
begin
    Y(1 to 4) <= not A(1 to 4) when G1_n = '0' else (1 to 4 => 'Z');
    Y(5 to 6) <= not A(5 to 6) when G2_n = '0' else (5 to 6 => 'Z');
end architecture rtl;
