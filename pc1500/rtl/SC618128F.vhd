-- SPDX-License-Identifier: GPL-3.0-or-later
-- SC618128F: 16 KB mask ROM. Synthesisable version of ../sc618128f.vhd.
-- The contents come from ../SC618128F_pkg.vhd, which is already synthesisable.
--
-- Differences from the simulation model:
--   * clk is a new port: the read is synchronous, so the ROM maps to block
--     RAM. D is valid one clk after A. clk must be much faster than the bus
--     cycle.
--   * D is always driven; DOE = '1' when nOE0 = '0' and nOE1 = '0'. Outside
--     the chip, drive the bus with D when DOE = '1'.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use work.SC618128F_pkg.ALL;

entity SC618128F is
    port (
        clk  : in  std_logic;
        nOE0 : in  std_logic;
        nOE1 : in  std_logic;
        A    : in  std_logic_vector(13 downto 0);
        D    : out std_logic_vector(7 downto 0);
        DOE  : out std_logic
    );
end entity SC618128F;

architecture rtl of SC618128F is
    subtype constrained_rom_t is rom_array_t(0 to rom_data'length-1);
    constant ROM : constrained_rom_t := rom_data;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            D <= ROM(to_integer(unsigned(A)));
        end if;
    end process;

    DOE <= '1' when (nOE0 = '0' and nOE1 = '0') else '0';
end architecture rtl;
