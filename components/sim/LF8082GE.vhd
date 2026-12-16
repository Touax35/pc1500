-- SPDX-License-Identifier: GPL-3.0-or-later
-- LF8082GE: the LCD glass of the PC-1500, simulation model.
--
-- The glass has 8 back-plates (H0 to H7, from the CPU) and 4 x 40 segment
-- electrodes (S1 to S40 of the four SC882G chips). A dot is the crossing of
-- one segment and one back-plate. Digital stand-in: back-plate Hp is '1' in
-- phase p, and a dot shows the level its segment had in that phase.
--
-- The glass keeps its picture in the layout of the display RAM, the layout
-- of the display buffer in the Sail emulator (sail-lh5801/src/c/pc1500_view.c):
--   byte  0 to  79: page 7600H, chips 1 (low nibble) and 3 (high nibble)
--   byte 80 to 159: page 7700H, chips 2 (low nibble) and 4 (high nibble)
-- Segment k (S(k + 1), k = 0 to 39) in phase p is byte 2 * k + p / 4 of the
-- page, bit p mod 4 of the chip's nibble. From there the Sail viewer gives
-- the place on the glass: the 156 x 7 dot matrix and the annunciators at
-- 764EH and 764FH. That map is the one this model takes; the electrode map
-- of the Service Manual (page 25) is not transcribed.
--
-- Architectures:
--   glass  (this file) keeps the picture in the signal "image", for a
--          waveform viewer. Needs nothing outside VHDL.
--   sdl    (LF8082GE_sdl.vhd) also draws the picture in an SDL3 window.
--          Needs devices/pc1500/sdl/lcd_view.c and SDL3 at link time
--          (tools/pc1500_sdl.sh). Analyse it after this file: GHDL then
--          takes it as the default architecture.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package LF8082GE_pkg is
    -- The picture: 160 bytes, in the layout of the display RAM (see above)
    type glass_t is array (0 to 159) of integer range 0 to 255;

    -- The phase that H selects: 0 to 7, or -1 when no back-plate (or more
    -- than one) is driven
    function phase_of(H : std_logic_vector(7 downto 0)) return integer;

    -- Store the segment levels of phase p of the four chips in g
    procedure glass_sample(variable g : inout glass_t; p : natural;
                           S1, S2, S3, S4 : std_logic_vector(40 downto 1));

    -- Wait for the next change of H and bring g up to date: clear it when no
    -- back-plate is driven, else sample the selected phase once H has been
    -- stable for settle. Call it from a process without a sensitivity list.
    procedure glass_scan(signal H : in std_logic_vector(7 downto 0);
                         signal S1, S2, S3, S4 : in std_logic_vector(40 downto 1);
                         variable g : inout glass_t; settle : time);
end package LF8082GE_pkg;

package body LF8082GE_pkg is
    function phase_of(H : std_logic_vector(7 downto 0)) return integer is
        variable p : integer := -1;
    begin
        for i in 0 to 7 loop
            if H(i) = '1' then
                if p >= 0 then
                    return -1;
                end if;
                p := i;
            end if;
        end loop;
        return p;
    end function;

    procedure glass_sample(variable g : inout glass_t; p : natural;
                           S1, S2, S3, S4 : std_logic_vector(40 downto 1)) is
        -- One chip: page byte offset (0 or 80), nibble bit offset (0 or 4)
        procedure chip(S : std_logic_vector(40 downto 1); page, nibble : natural) is
            variable i, m : natural;
        begin
            m := 2 ** (nibble + p mod 4);
            for k in 0 to 39 loop
                i := page + 2 * k + p / 4;
                if S(k + 1) = '1' then
                    if (g(i) / m) mod 2 = 0 then g(i) := g(i) + m; end if;
                else
                    if (g(i) / m) mod 2 = 1 then g(i) := g(i) - m; end if;
                end if;
            end loop;
        end procedure;
    begin
        chip(S1, 0, 0);
        chip(S3, 0, 4);
        chip(S2, 80, 0);
        chip(S4, 80, 4);
    end procedure;

    procedure glass_scan(signal H : in std_logic_vector(7 downto 0);
                         signal S1, S2, S3, S4 : in std_logic_vector(40 downto 1);
                         variable g : inout glass_t; settle : time) is
        variable p : integer;
    begin
        wait on H;
        loop
            if H = x"00" then
                g := (others => 0);
                return;
            end if;
            p := phase_of(H);
            if p < 0 then
                return;
            end if;
            wait on H for settle;
            if not H'event then
                glass_sample(g, p, S1, S2, S3, S4);
                return;
            end if;
        end loop;
    end procedure;
end package body LF8082GE_pkg;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.LF8082GE_pkg.all;

entity LF8082GE is
    generic (
        -- A phase is sampled this long after H selects it, when the segment
        -- outputs have settled. Must be shorter than one HA period.
        SETTLE  : time := 1 us;
        -- sdl architecture: the window is refreshed at least this often in
        -- simulated time, and on each change of the picture
        REFRESH : time := 1 ms
    );
    port (
        H : in std_logic_vector(7 downto 0);
        DP1_S : in  std_logic_vector(40 downto 1);
        DP2_S : in  std_logic_vector(40 downto 1);
        DP3_S : in  std_logic_vector(40 downto 1);
        DP4_S : in  std_logic_vector(40 downto 1)
    );
end entity LF8082GE;

architecture glass of LF8082GE is
    signal image : glass_t := (others => 0);
begin
    -- With no back-plate driven (DISP off), the glass is clear.
    scan : process
        variable g : glass_t := (others => 0);
    begin
        glass_scan(H, DP1_S, DP2_S, DP3_S, DP4_S, g, SETTLE);
        image <= g;
    end process;
end architecture glass;
