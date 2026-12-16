-- SPDX-License-Identifier: GPL-3.0-or-later
-- CE155: SRAM module with its real pins. Same ports as the simulation model
-- devices/ce155/sim/CE155.vhd, plus the clock clk.
--
-- This level has only the tri-state buffers. All the logic is in
-- CE155_core.vhd, which has no tri-state. The bidirectional bus D is driven
-- with DO when DOE = '1', and is released ('Z') otherwise. Use this entity at
-- a top-level pin or in a simulation board; inside an FPGA use CE155_core.
--
-- Difference from the simulation model: clk is a new port (the RAM write
-- clock, see components/rtl/HM6116.vhd). The simulation model has no clock.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity CE155 is
    port (
        clk   : in    std_logic;
        Y0    : in    std_logic;
        DME0  : in    std_logic;
        S     : in    std_logic_vector(3 downto 0);
        ODn   : in    std_logic;
        RWn   : in    std_logic;
        AD    : in    std_logic_vector(15 downto 0);
        D     : inout std_logic_vector(7 downto 0)
    );
end CE155;

architecture rtl of CE155 is
    signal do_s  : std_logic_vector(7 downto 0);
    signal doe_s : std_logic;
begin
    core : entity work.CE155_core
        port map (clk => clk, Y0 => Y0, DME0 => DME0, S => S, ODn => ODn,
                  RWn => RWn, AD => AD, DI => D, DO => do_s, DOE => doe_s);

    -- Tri-state buffers
    D <= do_s when doe_s = '1' else (others => 'Z');
end architecture rtl;
