-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H027 / sim
-- File                : T5810/CE158/src/TC40H027.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H027, triple 3-input NOR.
-- Documentation       : T5810/CE158/doc/CE158_connections.md
--
-- Gate 1: pins 1, 2, 13 -> 12.  Gate 2: pins 3, 4, 5 -> 6.  Gate 3: pins 9, 10, 11 -> 8.
-- Y(i) = not (A(i) or B(i) or C(i)).
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H027 is
    generic (TPD : time := 12 ns);
    port (
        A, B, C : in  std_logic_vector(1 to 3);
        Y       : out std_logic_vector(1 to 3)
    );
end entity TC40H027;

architecture sim of TC40H027 is
begin
    g : for i in 1 to 3 generate
        Y(i) <= not (To_X01(A(i)) or To_X01(B(i)) or To_X01(C(i))) after TPD;
    end generate;
end architecture sim;
