-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H000F / rtl
-- File                : T5810/pc1500/TC40H000F.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Toshiba TC40H000 quad 2-input NAND.
-- Documentation       : T5810/pc1500/doc/TC40H000F.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : T5810/pc1500/tb/tb_chips.vhd
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
-- ieee.numeric_std is not used by this model (no arithmetic on the vectors).

entity TC40H000F is
    port (
        a : in  std_logic_vector(3 downto 0); -- Input A of gates 1..4 (bit i = gate i+1)
        b : in  std_logic_vector(3 downto 0); -- Input B of gates 1..4 (bit i = gate i+1)
        o : out std_logic_vector(3 downto 0)  -- Output Y of gates 1..4: NOT (a AND b)
    );
end entity TC40H000F;

architecture rtl of TC40H000F is

begin

    -------------------------------------------------------------------------
    -- NAND function, applied bitwise to all four gates.
    -- Concurrent assignment: updates whenever a or b changes.
    -- Undefined inputs give 'X' on the affected output bits.
    -------------------------------------------------------------------------
    o <= not (a and b);

end architecture rtl;
