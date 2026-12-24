-- SPDX-License-Identifier: GPL-3.0-or-later
-- The 16 KB ROM of the microSD interface, two banks. Synchronous read: it maps
-- to block RAM. D is valid one clk after A.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.microsd1500_rom_pkg.all;

entity microsd1500_rom is
    port (
        clk : in  std_logic;
        A   : in  std_logic_vector(13 downto 0);       -- bit 13 = bank (PU)
        D   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of microsd1500_rom is
begin
    process (clk) begin
        if rising_edge(clk) then D <= MICROSD_ROM(to_integer(unsigned(A))); end if;
    end process;
end architecture;
