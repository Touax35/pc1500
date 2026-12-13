-- SPDX-License-Identifier: GPL-3.0-or-later
-- HM6116: 2K x 8 static RAM. Synthesisable version of ../HM6116.vhd.
--
-- Differences from the simulation model:
--   * clk is a new port: the write is synchronous. It happens on every rising
--     clk while CSn = '0' and WEn = '0', so the word holds the last bus value
--     (as the level-sensitive model does). clk must be much faster than the
--     bus cycle.
--   * The bidirectional IO bus is split: DI is the write data, DO the read
--     data, and DOE = '1' when the chip drives the bus (CSn = 0, WEn = 1,
--     OEn = 0). Outside the chip, drive the bus with DO when DOE = '1'.
--   * No undefined-address or tAW checks, no 'X' read data.
-- The read is asynchronous, so it maps to distributed RAM.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity HM6116 is
    port (
        clk : in  std_logic;
        A   : in  std_logic_vector(10 downto 0);
        DI  : in  std_logic_vector(7 downto 0);
        DO  : out std_logic_vector(7 downto 0);
        DOE : out std_logic;
        CSn : in  std_logic;
        OEn : in  std_logic;
        WEn : in  std_logic
    );
end entity HM6116;

architecture rtl of HM6116 is
    type ram_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    signal ram : ram_t := (others => (others => '0'));
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if CSn = '0' and WEn = '0' then
                ram(to_integer(unsigned(A))) <= DI;
            end if;
        end if;
    end process;

    DO  <= ram(to_integer(unsigned(A)));
    DOE <= '1' when (CSn = '0' and WEn = '1' and OEn = '0') else '0';
end architecture rtl;
