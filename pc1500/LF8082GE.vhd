-- SPDX-License-Identifier: GPL-3.0-or-later


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity LF8082GE is
    port (
        H : in std_logic_vector(7 downto 0);
        DP1_S : in  std_logic_vector(40 downto 1);
        DP2_S : in  std_logic_vector(40 downto 1);
        DP3_S : in  std_logic_vector(40 downto 1);
        DP4_S : in  std_logic_vector(40 downto 1)
    );
end entity LF8082GE;

architecture rtl of LF8082GE is

begin

end architecture rtl;
