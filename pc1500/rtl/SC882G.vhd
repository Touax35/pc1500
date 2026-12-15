-- SPDX-License-Identifier: GPL-3.0-or-later
-- SC882G: LCD segment driver, 80 words x 4 bits of display RAM. Synthesisable
-- version of ../SC882G.vhd: the same RAM map (segment B8 B7 B6 B4 B3 B2 B1,
-- half B5) and the same segment outputs.
--
-- Differences from the simulation model:
--   * clk is a new port: the write is synchronous (every rising clk while
--     CE = '0' and RW = '0'), and HA is sampled on clk: the phase counter
--     steps one clk after a rising edge of HA.
--   * The bidirectional DIO bus is split: DI, DO, DOE (DOE = '1' when CE = '0'
--     and RW = '1').
--   * A word that does not exist (segment >= 40) is ignored on write and
--     reads as 0. The simulation model leaves DIO undriven there.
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
    constant SEGMENTS : natural := 40;
    type memory_array is array (0 to 2 * SEGMENTS - 1) of std_logic_vector(3 downto 0);
    signal RAM     : memory_array := (others => (others => '0'));
    signal seg_b   : std_logic_vector(6 downto 0);   -- B8 B7 B6 B4 B3 B2 B1
    signal word    : natural range 0 to 255;          -- 2 * segment + half
    signal ha_q    : std_logic := '0';
    signal phase   : unsigned(2 downto 0) := (others => '0');
begin
    seg_b   <= B(8 downto 6) & B(4 downto 1);
    word    <= to_integer(unsigned(std_logic_vector'(seg_b & B(5))));

    process (clk)
    begin
        if rising_edge(clk) then
            if CE = '0' and RW = '0' and word < 2 * SEGMENTS then
                RAM(word) <= DI;
            end if;
            ha_q <= HA;
            if HA = '1' and ha_q = '0' then
                phase <= phase + 1;
            end if;
        end if;
    end process;

    DO  <= RAM(word) when word < 2 * SEGMENTS else (others => '0');
    DOE <= '1' when (CE = '0' and RW = '1') else '0';

    gen_s : for k in 0 to SEGMENTS - 1 generate
        S(k + 1) <= RAM(2 * k + to_integer(phase(2 downto 2)))(to_integer(phase(1 downto 0)))
                    when DIS = '1' else '0';
    end generate gen_s;
end architecture rtl;
