-- SPDX-License-Identifier: GPL-3.0-or-later
-- SC882G: LCD segment driver of the PC-1500, simulation model.
--
-- Display RAM: 40 segments x 8 back-plate phases = 80 words of 4 bits.
--   * A word is one half of one segment: segment k (0 to 39) is
--     B8 B7 B6 B4 B3 B2 B1, the half is B5. Half 0 holds phases 0 to 3,
--     half 1 holds phases 4 to 7; bit n of the word is phase 4 * half + n.
--   * The board wires B8..B1 to AD7, AD6, AD5, AD0, AD4, AD3, AD2, AD1. So the
--     byte at offset o of a display page (7600H, 7700H) is segment o / 2,
--     half o mod 2, and the ROM's offsets 00H to 4FH are the 80 words. This
--     is the layout of the display buffer in the Sail emulator
--     (sail-lh5801/src/c/pc1500_view.c): two bytes per dot column, the low
--     nibbles for one chip and the high nibbles for the other.
--   * A word with k >= 40 does not exist. A write there is ignored (with a
--     warning), a read leaves DIO undriven.
--
-- Segment outputs (digital stand-in, the multi-level drive is not modelled):
--   * The phase counter counts the rising edges of HA. On the board HA is
--     also the CPU's HIN input, so this counter and the CPU's back-plate
--     counter (H0 to H7) step together. Both start at 0. The chip has no
--     reset pin: a CPU reset clears the CPU counter and not this one.
--   * S(k + 1) is the RAM bit of segment k for the current phase while DIS
--     is '1', and '0' while DIS is '0'.
--   * VA and VB (bias voltages) are not used.
--
-- Write: level-sensitive, while CE = '0' and RW = '0'.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity SC882G is
    port (
        -- S
        -- LCD column control
        S : out std_logic_vector(40 downto 1);
        -- VA, VB: LCD backplate power supply inputs.
        VA : in std_logic;
        VB : in std_logic;
        -- DISP
        -- LCD on/off control signal output which can be set or reset by means of instruction.
        DIS : in std_logic;
        -- HA
        -- CPU internal divider output pin.
        -- It is used for the basic clock that drives the LCD that connected with HIN and the segment signal generating LSI.
        HA : in std_logic;
        -- DIO
        -- data bus
        DIO : inout std_logic_vector(4 downto 1);
        RW : in std_logic;
        CE : in std_logic;
        -- B
        -- Address bus
        B : in std_logic_vector(8 downto 1)
    );
end entity SC882G;

architecture SC882G_arch of SC882G is

    constant SEGMENTS : natural := 40;

    -- 80 words of 4 bits: word 2 * k + half
    type memory_array is array (0 to 2 * SEGMENTS - 1) of std_logic_vector(3 downto 0);
    signal RAM : memory_array := (others => (others => '0'));

    signal phase : natural range 0 to 7 := 0;

    -- Segment number from B: B8 B7 B6 B4 B3 B2 B1
    function segment_of(addr : std_logic_vector(8 downto 1)) return natural is
        variable seg : std_logic_vector(6 downto 0);
    begin
        seg := addr(8 downto 6) & addr(4 downto 1);
        return to_integer(unsigned(seg));
    end function;

    -- Word index of B, or -1 when there is no such word
    function word_of(addr : std_logic_vector(8 downto 1)) return integer is
    begin
        if is_x(addr) or segment_of(addr) >= SEGMENTS then
            return -1;
        end if;
        if addr(5) = '1' then
            return 2 * segment_of(addr) + 1;
        end if;
        return 2 * segment_of(addr);
    end function;

begin

    -- Write: while the chip is selected and RW is low
    write_ram : process(CE, RW, B, DIO)
        variable w : integer;
    begin
        if CE = '0' and RW = '0' then
            w := word_of(B);
            if w >= 0 then
                RAM(w) <= DIO;
            else
                report "SC882G: write to B = " & to_hstring(B) & " ignored: no such word"
                    severity warning;
            end if;
        end if;
    end process;

    -- Read: drives DIO only when the chip is selected, RW is high and the word exists
    DIO <= RAM(word_of(B)) when (CE = '0' and RW = '1' and word_of(B) >= 0)
           else (others => 'Z');

    -- Back-plate phase: one step per rising edge of HA
    count_phase : process(HA)
    begin
        if rising_edge(HA) then
            phase <= (phase + 1) mod 8;
        end if;
    end process;

    -- Segment outputs for the current phase
    drive_segments : process(RAM, phase, DIS)
    begin
        for k in 0 to SEGMENTS - 1 loop
            if DIS = '1' then
                S(k + 1) <= RAM(2 * k + phase / 4)(phase mod 4);
            else
                S(k + 1) <= '0';
            end if;
        end loop;
    end process;

end architecture SC882G_arch;
