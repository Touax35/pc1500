-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H000F / rtl
-- File                : components/rtl/TC40H000F.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H000F, quad 2-input
--                       NAND.
-- Reference model     : components/sim/TC40H000F.vhd (same ports, same function;
--                       the simulation model was already pure logic)
-- Documentation       : components/doc/TC40H000F.md
--
-- Function : o(n) = not (a(n) and b(n)) for each of the four gates.
--            Combinational, no state, no delay.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H000F is
    port (
        a : in  std_logic_vector(3 downto 0);   -- first input of each gate
        b : in  std_logic_vector(3 downto 0);   -- second input of each gate
        o : out std_logic_vector(3 downto 0)    -- gate outputs
    );
end entity TC40H000F;

architecture rtl of TC40H000F is
begin
    o <= not (a and b);
end architecture rtl;
