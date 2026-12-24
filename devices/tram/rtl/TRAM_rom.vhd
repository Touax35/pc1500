-- SPDX-License-Identifier: GPL-3.0-or-later
-- The 8 KB ROM of the TRAMsoft module (8000H-9FFFH (PV=0), ME0). Synchronous read: it maps to block RAM.
-- D is valid one clk after A.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.TRAM_rom_pkg.all;

entity TRAM_rom is
    port (
        clk : in  std_logic;
        A   : in  std_logic_vector(12 downto 0);
        D   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of TRAM_rom is
begin
    process (clk) begin
        if rising_edge(clk) then D <= TRAM_DATA(to_integer(unsigned(A))); end if;
    end process;
end architecture;
