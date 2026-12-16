-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H138 / rtl
-- File                : components/rtl/TC40H138.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H138, 3-to-8
--                       decoder (74HC138 function).
-- Reference model     : components/sim/TC40H138.vhd
-- Documentation       : components/doc/TC40H138.md
--
-- Truth table (outputs are active low):
--   enabled  = G1 = '1' and nG2A = '0' and nG2B = '0'
--   enabled     : Y(to_integer(A)) = '0', every other Y bit = '1'
--   not enabled : all Y bits = '1'
--
-- Differences from the simulation model:
--   * Pure combinational logic. No assertion, and no 'X' outputs for undefined
--     inputs: an undefined value cannot exist in hardware.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H138 is
    port (
        A    : in  std_logic_vector(2 downto 0);   -- select input, A(2) is the MSB
        G1   : in  std_logic;                      -- enable, active high
        nG2A : in  std_logic;                      -- enable, active low
        nG2B : in  std_logic;                      -- enable, active low
        Y    : out std_logic_vector(7 downto 0)    -- outputs, active low, one-hot
    );
end entity TC40H138;

architecture rtl of TC40H138 is
begin
    -- A one in position A is shifted into a byte and inverted: the selected
    -- output is the only '0'.
    Y <= (others => '1') when G1 = '0' or nG2A = '1' or nG2B = '1' else
         not std_logic_vector(shift_left(to_unsigned(1, 8), to_integer(unsigned(A))));
end architecture rtl;
