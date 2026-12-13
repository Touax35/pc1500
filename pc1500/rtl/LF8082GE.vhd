-- SPDX-License-Identifier: GPL-3.0-or-later
-- LF8082GE: LCD glass. Synthesisable version of ../LF8082GE.vhd: the same
-- entity. It has inputs only and no logic, so it synthesises to nothing.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LF8082GE is
    port (
        H     : in std_logic_vector(7 downto 0);
        DP1_S : in std_logic_vector(40 downto 1);
        DP2_S : in std_logic_vector(40 downto 1);
        DP3_S : in std_logic_vector(40 downto 1);
        DP4_S : in std_logic_vector(40 downto 1)
    );
end entity LF8082GE;

architecture rtl of LF8082GE is
begin
end architecture rtl;
