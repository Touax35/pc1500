-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SC613128A07 / rtl
-- File                : components/rtl/SC613128A07.vhd
-- Purpose             : Synthesisable version of components/sim/SC613128A07.vhd, the
--                       CE-158 mask ROM (16K x 8).
--
-- The contents come from components/sim/SC613128A07_pkg.vhd, which is already
-- synthesisable. Differences from the simulation model (as components/rtl/
-- SC618128F.vhd):
--   * clk is a new port: the read is synchronous, so the ROM maps to block RAM.
--     D is valid one clk after A.
--   * D is always driven; DOE = '1' when CS_n, OE1_n and OE2_n are all low.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.SC613128A07_pkg.all;

entity SC613128A07 is
    port (
        clk   : in  std_logic;
        A     : in  std_logic_vector(13 downto 0);
        CS_n  : in  std_logic;                     -- pin 20
        OE1_n : in  std_logic;                     -- pin 27
        OE2_n : in  std_logic;                     -- pin 22
        D     : out std_logic_vector(7 downto 0);
        DOE   : out std_logic
    );
end entity SC613128A07;

architecture rtl of SC613128A07 is
begin
    process (clk)
    begin
        if rising_edge(clk) then
            D <= CE158_ROM(to_integer(unsigned(A)));
        end if;
    end process;

    DOE <= '1' when CS_n = '0' and OE1_n = '0' and OE2_n = '0' else '0';
end architecture rtl;
