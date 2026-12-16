-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : LF8082GE / rtl
-- File                : components/rtl/LF8082GE.vhd
-- Purpose             : Placeholder for the Sharp LF8082GE LCD glass. Keeps the
--                       glass pins in the netlist; the real display model is in
--                       components/sim/LF8082GE.vhd.
-- Reference model     : components/sim/LF8082GE.vhd
-- Documentation       : devices/pc1500/doc/LCD.md
--
-- The glass only has inputs and no logic, so this entity is empty and
-- synthesises to nothing.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LF8082GE is
    port (
        H     : in std_logic_vector(7 downto 0);    -- common (scan) lines from the LH5801
        DP1_S : in std_logic_vector(40 downto 1);   -- segment lines of driver 1
        DP2_S : in std_logic_vector(40 downto 1);   -- segment lines of driver 2
        DP3_S : in std_logic_vector(40 downto 1);   -- segment lines of driver 3
        DP4_S : in std_logic_vector(40 downto 1)    -- segment lines of driver 4
    );
end entity LF8082GE;

architecture rtl of LF8082GE is
begin
end architecture rtl;
