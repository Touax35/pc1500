-- SPDX-License-Identifier: GPL-3.0-or-later
-- SC882G: LCD driver, 40 words x 4 bits of display RAM. Synthesisable version
-- of ../SC882G.vhd.
--
-- Differences from the simulation model:
--   * clk is a new port: the write is synchronous (every rising clk while
--     CE = '0' and RW = '0').
--   * The bidirectional DIO bus is split: DI, DO, DOE (DOE = '1' when CE = '0'
--     and RW = '1').
--   * Addresses B >= 40 are ignored on write and read as 0. The simulation
--     model indexes out of range there.
--   * S (the segment outputs) is held at 0. The simulation model leaves S
--     undriven, and no document in this repository defines how the RAM maps
--     onto S. Open point: define the scan.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity SC882G is
    port (
        clk : in  std_logic;
        S   : out std_logic_vector(40 downto 1);
        VA  : in  std_logic;
        VB  : in  std_logic;
        DIS : in  std_logic;
        HA  : in  std_logic;
        DI  : in  std_logic_vector(4 downto 1);
        DO  : out std_logic_vector(4 downto 1);
        DOE : out std_logic;
        RW  : in  std_logic;
        CE  : in  std_logic;
        B   : in  std_logic_vector(8 downto 1)
    );
end entity SC882G;

architecture rtl of SC882G is
    type memory_array is array (0 to 39) of std_logic_vector(3 downto 0);
    signal RAM    : memory_array := (others => (others => '0'));
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if CE = '0' and RW = '0' and unsigned(B) < 40 then
                RAM(to_integer(unsigned(B))) <= DI;
            end if;
        end if;
    end process;

    DO  <= RAM(to_integer(unsigned(B))) when unsigned(B) < 40 else (others => '0');
    DOE <= '1' when (CE = '0' and RW = '1') else '0';

    S <= (others => '0');
end architecture rtl;
