-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================================
-- iws_display: the picture of the IWS Video Interface (pc1500/devices/iws).
-- Character generator, on the pixel clock. The CRT controller (MC6845) and the
-- memories are in iws_video. The CRT controller gives the cell address, the scan
-- line, the cursor and the sync. This unit reads the memories, one clk later for each
-- step, and makes the pixels. With 80 x 25 cells the text is 1280 x 550 pixels,
-- centered down in 1280 x 720.
--
-- A dot is on when the text character (font EPROM, set chosen by D400 bit 2) or
-- the graphics character (user character RAM, scan lines 0 to 9) has it. The color
-- byte of the cell gives background (high nibble) and foreground (low nibble) as
-- IRGB. A color byte of 00 shows the default colors: the ROM leaves 00 in the color
-- RAM after its start, and on a monochrome output the color RAM is not seen.
-- D400 bit 1 swaps foreground and background. The cursor swaps them too, in its cell.
--
-- The mode register comes from another clock. It is taken at the start of each
-- vertical blanking, as the CRT controller does with its registers.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity iws_display is
    generic (
        FG_COLOR : std_logic_vector(23 downto 0) := x"E0E0E0";
        BG_COLOR : std_logic_vector(23 downto 0) := x"000000"
    );
    port (
        clk        : in  std_logic;
        -- memories of iws_video
        v_cell     : out std_logic_vector(10 downto 0);
        v_text     : in  std_logic_vector(7 downto 0);
        v_color    : in  std_logic_vector(7 downto 0);
        v_graph    : in  std_logic_vector(7 downto 0);
        v_font_a   : out std_logic_vector(12 downto 0);
        v_font_d   : in  std_logic_vector(7 downto 0);
        v_user_a   : out std_logic_vector(11 downto 0);
        v_user_d   : in  std_logic_vector(7 downto 0);
        -- mode register and CRT controller of iws_video
        mode       : in  std_logic_vector(2 downto 0);
        v_ma       : in  std_logic_vector(13 downto 0);
        v_ra       : in  std_logic_vector(4 downto 0);
        v_dot      : in  std_logic_vector(2 downto 0);
        v_de       : in  std_logic;
        v_cursor   : in  std_logic;
        v_hs       : in  std_logic;
        v_vs       : in  std_logic;
        v_hde      : in  std_logic;
        v_frame    : in  std_logic;
        -- picture
        rgb        : out std_logic_vector(23 downto 0);
        hs         : out std_logic;
        vs         : out std_logic;
        de         : out std_logic
    );
end entity;

architecture rtl of iws_display is
    signal mode1, mode2, mode_r : std_logic_vector(2 downto 0) := "000";

    -- pipeline: s0 cell address, s1 cell bytes and glyph address, s2 glyph bytes, then the pixel
    type pipe_t is record
        de, hs, vs, text, cur : std_logic;
        dot : natural range 0 to 7;
        ra  : unsigned(4 downto 0);
    end record;
    constant PIPE0 : pipe_t := ('0', '0', '0', '0', '0', 0, (others => '0'));
    signal s0 : pipe_t;
    signal s1, s2 : pipe_t := PIPE0;
    signal attr : std_logic_vector(7 downto 0) := (others => '0');

    -- IRGB to 24 bits
    function irgb(c : std_logic_vector(3 downto 0)) return std_logic_vector is
        variable v : std_logic_vector(23 downto 0);
        function level(on_bit, hi : std_logic) return std_logic_vector is
        begin
            if on_bit = '1' and hi = '1' then return x"FF";
            elsif on_bit = '1' then return x"AA";
            elsif hi = '1' then return x"55";
            else return x"00"; end if;
        end function;
    begin
        v(23 downto 16) := level(c(2), c(3));
        v(15 downto 8)  := level(c(1), c(3));
        v(7 downto 0)   := level(c(0), c(3));
        return v;
    end function;
begin
    process (clk) begin
        if rising_edge(clk) then
            mode1 <= mode; mode2 <= mode1;
            if v_frame = '1' then mode_r <= mode2; end if;
        end if;
    end process;

    -- s0: the cell. The memories have 2 KB, so the upper address bits are not used.
    v_cell <= v_ma(10 downto 0);
    s0 <= (de => v_hde, hs => v_hs, vs => v_vs, text => v_de, cur => v_cursor,
           dot => to_integer(unsigned(v_dot)), ra => unsigned(v_ra));

    -- s1: the cell bytes are there, give the glyph addresses
    v_font_a <= mode_r(2) & v_text & std_logic_vector(s1.ra(3 downto 0));
    v_user_a <= v_graph & std_logic_vector(s1.ra(3 downto 0));

    pixels : process (clk)
        variable bits : std_logic_vector(7 downto 0);
        variable on_p : std_logic;
        variable fg, bg : std_logic_vector(23 downto 0);
    begin
        if rising_edge(clk) then
            s1 <= s0;
            s2 <= s1;
            attr <= v_color;
            -- s2: the pixel. Bit 7 is the left dot.
            bits := (others => '0');
            if s2.ra < 16 then bits := v_font_d; end if;
            if s2.ra < 10 then bits := bits or v_user_d; end if;
            on_p := (bits(7 - s2.dot) xor s2.cur xor mode_r(1)) and s2.text;
            if attr = x"00" then fg := FG_COLOR; bg := BG_COLOR;
            else fg := irgb(attr(3 downto 0)); bg := irgb(attr(7 downto 4)); end if;
            if s2.de = '0' then rgb <= (others => '0');
            elsif s2.text = '0' then rgb <= BG_COLOR;
            elsif on_p = '1' then rgb <= fg;
            else rgb <= bg; end if;
            de <= s2.de; hs <= s2.hs; vs <= s2.vs;
        end if;
    end process;
end architecture;
