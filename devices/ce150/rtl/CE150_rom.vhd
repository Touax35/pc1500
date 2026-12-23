-- SPDX-License-Identifier: GPL-3.0-or-later
-- The 8 KB ROM of the CE-150 (A000H-BFFFH, ME0). Synchronous read: it maps to block RAM.
-- D is valid one clk after A.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.CE150_rom_pkg.all;

entity CE150_rom is
    port (
        clk : in  std_logic;
        A   : in  std_logic_vector(12 downto 0);
        D   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of CE150_rom is
begin
    process (clk) begin
        if rising_edge(clk) then D <= CE150_DATA(to_integer(unsigned(A))); end if;
    end process;
end architecture;
