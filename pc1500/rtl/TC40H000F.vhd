-- SPDX-License-Identifier: GPL-3.0-or-later
-- TC40H000F: quad 2-input NAND. Synthesisable version of ../TC40H000F.vhd
-- (same ports, same function; the simulation model was already pure logic).
library ieee;
use ieee.std_logic_1164.all;

entity TC40H000F is
    port (
        a : in  std_logic_vector(3 downto 0);
        b : in  std_logic_vector(3 downto 0);
        o : out std_logic_vector(3 downto 0)
    );
end entity TC40H000F;

architecture rtl of TC40H000F is
begin
    o <= not (a and b);
end architecture rtl;
