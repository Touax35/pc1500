-- SPDX-License-Identifier: GPL-3.0-or-later
-- TC40H139: dual 2-to-4 decoder. Synthesisable version of ../TC40H139.vhd.
-- Same ports. Pure combinational logic, no assertion, no 'X' outputs.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H139 is
    port (
        nG1 : in  std_logic;
        A1  : in  std_logic;
        B1  : in  std_logic;
        Y1  : out std_logic_vector(3 downto 0);
        nG2 : in  std_logic;
        A2  : in  std_logic;
        B2  : in  std_logic;
        Y2  : out std_logic_vector(3 downto 0)
    );
end entity TC40H139;

architecture rtl of TC40H139 is
    signal s1, s2 : unsigned(1 downto 0);
begin
    s1 <= B1 & A1;
    s2 <= B2 & A2;

    gen_y : for n in 0 to 3 generate
        Y1(n) <= '0' when (nG1 = '0' and to_integer(s1) = n) else '1';
        Y2(n) <= '0' when (nG2 = '0' and to_integer(s2) = n) else '1';
    end generate gen_y;
end architecture rtl;
