-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SC882G / rtl
-- File                : components/rtl/SC882G.vhd
-- Purpose             : Synthesisable model of the Sharp SC882G LCD segment
--                       driver: 80 words x 4 bits of display RAM and 40 segment
--                       outputs.
-- Reference model     : components/sim/SC882G.vhd
-- Documentation       : devices/pc1500/doc/LCD.md
--
-- RAM map : the word address is the pins B8 B7 B6 B4 B3 B2 B1 (segment number,
--           0 to 39) followed by B5 (half: which 4-bit nibble of the segment).
--           word = 2 * segment + half.
-- Display : HA steps a 3-bit phase counter. In phase p the segment output
--           S(k + 1) shows bit (p mod 4) of RAM word (2 * k + p / 4), so the
--           8 phases scan the 8 bits stored per segment. DIS = '0' blanks
--           every output.
--
-- Differences from the simulation model:
--   * clk is a new port: the write is synchronous (every rising clk while
--     CE = '0' and RW = '0'), and HA is sampled on clk: the phase counter
--     steps one clk after a rising edge of HA.
--   * The bidirectional DIO bus is split: DI, DO, DOE (DOE = '1' when CE = '0'
--     and RW = '1').
--   * SEG_OUT = false leaves out the segment outputs (S stays '0'). They read all the words at
--     the same time, so with them the display RAM must be flip-flops. Without them it maps to
--     LUT RAM. A board that shows the picture through RD_B and RD_Q does not need S.
--   * RD_B and RD_Q are a second, read-only port (see the port comment).
--   * A word that does not exist (segment >= 40) is ignored on write and
--     reads as 0. The simulation model leaves DIO undriven there.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity SC882G is
    generic (
        SEG_OUT : boolean := true                  -- false: no segment outputs, see above
    );
    port (
        clk : in  std_logic;                       -- model clock (not a chip pin)
        S   : out std_logic_vector(40 downto 1);   -- segment outputs
        VA  : in  std_logic;                       -- LCD supply, unused
        VB  : in  std_logic;                       -- LCD supply, unused
        DIS : in  std_logic;                       -- display enable, '0' blanks S
        HA  : in  std_logic;                       -- scan clock, rising edge = next phase
        DI  : in  std_logic_vector(4 downto 1);    -- write data
        DO  : out std_logic_vector(4 downto 1);    -- read data (valid when DOE = '1')
        DOE : out std_logic;                       -- '1' = the chip drives the bus
        RW  : in  std_logic;                       -- '1' = read, '0' = write
        CE  : in  std_logic;                       -- chip enable, active low
        B   : in  std_logic_vector(8 downto 1);    -- address pins, see RAM map
        -- Not a chip pin: a second, read-only port to the display RAM, for a host that shows the
        -- picture (nano1500/). RD_B has the same meaning as B. RD_Q is the word, with no latency.
        RD_B : in  std_logic_vector(8 downto 1) := (others => '0');
        RD_Q : out std_logic_vector(4 downto 1)
    );
end entity SC882G;

architecture rtl of SC882G is
    constant SEGMENTS : natural := 40;
    -- Two 4-bit words per segment: the 8 bits shown over the 8 scan phases.
    type memory_array is array (0 to 2 * SEGMENTS - 1) of std_logic_vector(3 downto 0);
    -- Power-up contents are zero (blank display).
    signal RAM     : memory_array := (others => (others => '0'));
    signal seg_b   : std_logic_vector(6 downto 0);   -- B8 B7 B6 B4 B3 B2 B1
    signal word    : natural range 0 to 255;          -- 2 * segment + half
    signal rd_word : natural range 0 to 255;          -- the same, for RD_B
    signal ha_q    : std_logic := '0';                -- HA one clk ago, for edge detection
    signal phase   : unsigned(2 downto 0) := (others => '0');   -- scan phase 0 to 7
begin
    seg_b   <= B(8 downto 6) & B(4 downto 1);
    word    <= to_integer(unsigned(std_logic_vector'(seg_b & B(5))));

    -- Synchronous write and scan phase counter.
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

    rd_word <= to_integer(unsigned(std_logic_vector'(RD_B(8 downto 6) & RD_B(4 downto 1) & RD_B(5))));
    RD_Q <= RAM(rd_word) when rd_word < 2 * SEGMENTS else (others => '0');

    DO  <= RAM(word) when word < 2 * SEGMENTS else (others => '0');
    DOE <= '1' when (CE = '0' and RW = '1') else '0';

    -- phase(2) picks the nibble of the segment, phase(1 downto 0) the bit in it.
    gen_seg : if SEG_OUT generate
        gen_s : for k in 0 to SEGMENTS - 1 generate
            S(k + 1) <= RAM(2 * k + to_integer(phase(2 downto 2)))(to_integer(phase(1 downto 0)))
                        when DIS = '1' else '0';
        end generate gen_s;
    end generate gen_seg;
    gen_no_seg : if not SEG_OUT generate
        S <= (others => '0');
    end generate gen_no_seg;
end architecture rtl;
