-- SPDX-License-Identifier: GPL-3.0-or-later
-- TC40H138: 3-to-8 decoder. Synthesisable version of ../TC40H138.vhd.
-- Same ports. Pure combinational logic: no assertion, no 'X' outputs for
-- undefined inputs (not representable in hardware).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H138 is
    port (
        A    : in  std_logic_vector(2 downto 0);
        G1   : in  std_logic;
        nG2A : in  std_logic;
        nG2B : in  std_logic;
        Y    : out std_logic_vector(7 downto 0)
    );
end entity TC40H138;

architecture rtl of TC40H138 is
    signal en : std_logic;
begin
    en <= G1 and (not nG2A) and (not nG2B);

    gen_y : for n in 0 to 7 generate
        Y(n) <= '0' when (en = '1' and to_integer(unsigned(A)) = n) else '1';
    end generate gen_y;
end architecture rtl;
