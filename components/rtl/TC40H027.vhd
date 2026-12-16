-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H027 / rtl
-- File                : components/rtl/TC40H027.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H027, triple 3-input NOR.
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- Gate 1: pins 1, 2, 13 -> 12.  Gate 2: pins 3, 4, 5 -> 6.  Gate 3: pins 9, 10, 11 -> 8.
-- Y(i) = not (A(i) or B(i) or C(i)).
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H027 is
    port (
        A, B, C : in  std_logic_vector(1 to 3);   -- inputs of gate 1 to 3
        Y       : out std_logic_vector(1 to 3)    -- output of gate 1 to 3
    );
end entity TC40H027;

architecture rtl of TC40H027 is
begin
    -- Vector operators act on the three gates at once, bit i is gate i.
    Y <= not (A or B or C);
end architecture rtl;
