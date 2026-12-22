-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SC613128F / rtl
-- File                : components/rtl/SC613128F.vhd
-- Purpose             : Synthesisable model of the Sharp SC613128F mask ROM,
--                       16K x 8 bits. The contents come from SC613128F_pkg.vhd
--                       (generated from the ROM image, already synthesisable).
-- Reference model     : components/sim/sc613128f.vhd
--
-- Differences from the simulation model:
--   * clk is a new port: the read is synchronous, so the ROM maps to block
--     RAM. D is valid one clk after A. clk must be much faster than the bus
--     cycle.
--   * D is always driven; DOE = '1' when nOE0 = '0' and nOE1 = '0'. Outside
--     the chip, drive the bus with D when DOE = '1'.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use work.SC613128F_pkg.ALL;

entity SC613128F is
    port (
        clk  : in  std_logic;                      -- read clock, faster than the bus cycle
        nOE0 : in  std_logic;                      -- output enable 0, active low
        nOE1 : in  std_logic;                      -- output enable 1, active low
        A    : in  std_logic_vector(13 downto 0);  -- address
        D    : out std_logic_vector(7 downto 0);   -- data, one clk after A
        DOE  : out std_logic                       -- '1' = the chip drives the bus
    );
end entity SC613128F;

architecture rtl of SC613128F is
    -- The package array is unconstrained; give it a fixed size for synthesis.
    subtype constrained_rom_t is rom_array_t(0 to rom_data'length-1);
    constant ROM : constrained_rom_t := rom_data;
begin
    -- Registered read: this is what lets the tool use block RAM.
    process (clk)
    begin
        if rising_edge(clk) then
            D <= ROM(to_integer(unsigned(A)));
        end if;
    end process;

    DOE <= '1' when (nOE0 = '0' and nOE1 = '0') else '0';
end architecture rtl;
