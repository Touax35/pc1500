-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H139 / rtl
-- File                : components/rtl/TC40H139.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H139, dual 2-to-4
--                       decoder (74HC139 function).
-- Reference model     : components/sim/TC40H139.vhd
-- Documentation       : components/doc/TC40H139.md
--
-- The two decoders are independent. For each one (outputs are active low):
--   nG = '0' : Y(to_integer(B & A)) = '0', every other Y bit = '1'
--   nG = '1' : all Y bits = '1'
--
-- Differences from the simulation model:
--   * Pure combinational logic. No assertion, and no 'X' outputs for undefined
--     inputs: an undefined value cannot exist in hardware.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H139 is
    port (
        -- Decoder 1
        nG1 : in  std_logic;                      -- enable, active low
        A1  : in  std_logic;                      -- select LSB
        B1  : in  std_logic;                      -- select MSB
        Y1  : out std_logic_vector(3 downto 0);   -- outputs, active low, one-hot
        -- Decoder 2
        nG2 : in  std_logic;                      -- enable, active low
        A2  : in  std_logic;                      -- select LSB
        B2  : in  std_logic;                      -- select MSB
        Y2  : out std_logic_vector(3 downto 0)    -- outputs, active low, one-hot
    );
end entity TC40H139;

architecture rtl of TC40H139 is
    signal s1, s2 : unsigned(1 downto 0);         -- select value of each decoder
begin
    s1 <= B1 & A1;
    s2 <= B2 & A2;

    gen_y : for n in 0 to 3 generate
        Y1(n) <= '0' when (nG1 = '0' and to_integer(s1) = n) else '1';
        Y2(n) <= '0' when (nG2 = '0' and to_integer(s2) = n) else '1';
    end generate gen_y;
end architecture rtl;
