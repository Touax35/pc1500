-- SPDX-License-Identifier: GPL-3.0-or-later
-- The IWS Video Interface on the 60-pin connector of the PC-1500. Specification:
-- ../doc/SPECIFICATION.md.
--
--   8000-9FFF  ME0  ROM, 8 KB, visible when PV = 0
--   5000-5FFF  ME1  user character RAM, 16 bytes a character
--   6000-67FF  ME1  color RAM, one byte a cell: background, foreground (IRGB)
--   6800-6FFF  ME1  graphics RAM, one user character code a cell
--   7000-77FF  ME1  video RAM, one character code a cell
--   7800-7FFF  ME1  MC6845 CRT controller: even = register select, odd = data
--   D400-D4FF  ME1  mode register: bit 0 = 40 columns, 1 = inverse, 2 = character set 2
--
-- This is the bus side, the memories and the CRT controller (components/rtl/MC6845.vhd).
-- The pixels are made outside (iws_display.vhd), from the addresses of the
-- CRT controller and the second port of the memories (vclk). v_cell is normally v_ma.
-- clk is the FPGA clock, PHI_OS the clock of the CPU bus. Each RAM has one port on each clock and maps to one block RAM.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.iws_rom_pkg.all;

entity iws_video is
    generic (
        H_BACK    : positive := 220;                   -- back porch of the HDMI mode, see MC6845
        BLINK_BIT : natural range 0 to 3 := 3;
        ROM_ON    : boolean := true;                   -- false: no ROM (nano1500/rtl/cpm, ME0 is all RAM)
        ASCII     : boolean := false                   -- true: ASCII shapes for ' [ \ ] and ` in the font
    );
    port (
        clk     : in  std_logic;
        RESET   : in  std_logic;                       -- '1' = reset
        PHI_OS  : in  std_logic;
        AD      : in  std_logic_vector(15 downto 0);
        DI      : in  std_logic_vector(7 downto 0);
        DO      : out std_logic_vector(7 downto 0);
        DOE     : out std_logic;
        ME1     : in  std_logic;
        RW      : in  std_logic;                       -- '1' = read
        DME0    : in  std_logic;
        PV      : in  std_logic;
        -- display side: the data come one vclk after the address
        vclk      : in  std_logic;
        vrst      : in  std_logic;
        v_cell    : in  std_logic_vector(10 downto 0); -- cell address: video, color and graphics RAM
        v_text    : out std_logic_vector(7 downto 0);
        v_color   : out std_logic_vector(7 downto 0);
        v_graph   : out std_logic_vector(7 downto 0);
        v_font_a  : in  std_logic_vector(12 downto 0); -- set, code, scan line
        v_font_d  : out std_logic_vector(7 downto 0);
        v_user_a  : in  std_logic_vector(11 downto 0); -- code, scan line
        v_user_d  : out std_logic_vector(7 downto 0);
        -- CRT controller, on vclk (see MC6845)
        v_ma      : out std_logic_vector(13 downto 0);
        v_ra      : out std_logic_vector(4 downto 0);
        v_dot     : out std_logic_vector(2 downto 0);
        v_de      : out std_logic;
        v_cursor  : out std_logic;
        v_hs      : out std_logic;
        v_vs      : out std_logic;
        v_hde     : out std_logic;
        v_frame   : out std_logic;
        -- registers (clk domain). The CRT registers are for testbenches
        mode        : out std_logic_vector(2 downto 0);  -- D400: set 2, inverse, 40 columns
        crtc_r1     : out std_logic_vector(7 downto 0);
        crtc_r10    : out std_logic_vector(6 downto 0);
        crtc_cursor : out std_logic_vector(13 downto 0)  -- R14, R15
    );
end entity;

architecture rtl of iws_video is
    type ram2k_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    type ram4k_t is array (0 to 4095) of std_logic_vector(7 downto 0);
    signal text_ram, color_ram, graph_ram : ram2k_t := (others => (others => '0'));
    signal user_ram : ram4k_t := (others => (others => '0'));

    signal text_q, color_q, graph_q, user_q, rom_q, crtc_q : std_logic_vector(7 downto 0);
    signal rom_sel, text_sel, color_sel, graph_sel, user_sel, crtc_sel, mode_sel : std_logic;
    signal rom_oe, text_oe, color_oe, graph_oe, user_oe : std_logic := '0';
    signal text_we, color_we, graph_we, user_we, wr : std_logic;
    signal phi_q : std_logic := '0';
    signal crtc_oe, crtc_csn : std_logic;

    signal mode_r : std_logic_vector(2 downto 0) := (others => '0');

    -- The card shows the PC-1500 characters at 27H and 5BH to 5DH, and nothing at 60H.
    function font_for(ascii_on : boolean) return iws_rom_t is
        type shape_t is array (0 to 6) of std_logic_vector(7 downto 0);     -- scan lines 1 to 7
        variable f : iws_rom_t := IWS_FONT;
        procedure put(code : natural; s : shape_t) is
        begin
            for set in 0 to 1 loop
                for i in 0 to 15 loop f(set * 4096 + code * 16 + i) := x"00"; end loop;
                for i in s'range loop f(set * 4096 + code * 16 + 1 + i) := s(i); end loop;
            end loop;
        end procedure;
    begin
        if ascii_on then
            put(16#27#, (x"04", x"04", x"08", x"00", x"00", x"00", x"00"));
            put(16#5B#, (x"1C", x"10", x"10", x"10", x"10", x"10", x"1C"));
            put(16#5C#, (x"00", x"20", x"10", x"08", x"04", x"02", x"00"));
            put(16#5D#, (x"1C", x"04", x"04", x"04", x"04", x"04", x"1C"));
            put(16#60#, (x"10", x"10", x"08", x"00", x"00", x"00", x"00"));
        end if;
        return f;
    end function;
    constant FONT : iws_rom_t := font_for(ASCII);
begin
    rom_sel   <= '1' when ROM_ON and AD(15 downto 13) = "100" and ME1 = '0' and PV = '0' and DME0 = '1' and RW = '1' else '0';
    user_sel  <= '1' when ME1 = '1' and AD(15 downto 12) = "0101" else '0';
    color_sel <= '1' when ME1 = '1' and AD(15 downto 11) = "01100" else '0';
    graph_sel <= '1' when ME1 = '1' and AD(15 downto 11) = "01101" else '0';
    text_sel  <= '1' when ME1 = '1' and AD(15 downto 11) = "01110" else '0';
    crtc_sel  <= '1' when ME1 = '1' and AD(15 downto 11) = "01111" else '0';
    mode_sel  <= '1' when ME1 = '1' and AD(15 downto 8) = x"D4" else '0';

    -- Writes take place on the rising edge of PHI_OS, as for the LH5810.
    wr <= '1' when RW = '0' and PHI_OS = '1' and phi_q = '0' else '0';
    text_we  <= wr and text_sel;
    color_we <= wr and color_sel;
    graph_we <= wr and graph_sel;
    user_we  <= wr and user_sel;

    -- CPU port of the memories. No read while writing: one block RAM port.
    process (clk) begin
        if rising_edge(clk) then
            if text_we = '1' then text_ram(to_integer(unsigned(AD(10 downto 0)))) <= DI;
            else text_q <= text_ram(to_integer(unsigned(AD(10 downto 0)))); end if;
        end if;
    end process;
    process (clk) begin
        if rising_edge(clk) then
            if color_we = '1' then color_ram(to_integer(unsigned(AD(10 downto 0)))) <= DI;
            else color_q <= color_ram(to_integer(unsigned(AD(10 downto 0)))); end if;
        end if;
    end process;
    process (clk) begin
        if rising_edge(clk) then
            if graph_we = '1' then graph_ram(to_integer(unsigned(AD(10 downto 0)))) <= DI;
            else graph_q <= graph_ram(to_integer(unsigned(AD(10 downto 0)))); end if;
        end if;
    end process;
    process (clk) begin
        if rising_edge(clk) then
            if user_we = '1' then user_ram(to_integer(unsigned(AD(11 downto 0)))) <= DI;
            else user_q <= user_ram(to_integer(unsigned(AD(11 downto 0)))); end if;
        end if;
    end process;
    g_rom : if ROM_ON generate
        process (clk) begin
            if rising_edge(clk) then rom_q <= IWS_ROM(to_integer(unsigned(AD(12 downto 0)))); end if;
        end process;
    end generate g_rom;
    g_no_rom : if not ROM_ON generate
        rom_q <= (others => '0');
    end generate g_no_rom;

    -- display port of the memories
    process (vclk) begin
        if rising_edge(vclk) then
            v_text   <= text_ram(to_integer(unsigned(v_cell)));
            v_color  <= color_ram(to_integer(unsigned(v_cell)));
            v_graph  <= graph_ram(to_integer(unsigned(v_cell)));
            v_font_d <= FONT(to_integer(unsigned(v_font_a)));
            v_user_d <= user_ram(to_integer(unsigned(v_user_a)));
        end if;
    end process;

    -- CRT controller. The reset of the card turns its cursor off.
    crtc_csn <= not crtc_sel;
    crtc : entity work.MC6845
        generic map (H_BACK => H_BACK, BLINK_BIT => BLINK_BIT, RESET_CURSOR_OFF => true)
        port map (
            clk => clk, RESET => RESET, CSn => crtc_csn, RS => AD(0), RWn => RW, E_EN => wr,
            DI => DI, DO => crtc_q, DOE => crtc_oe,
            vclk => vclk, vrst => vrst, WIDE => mode_r(0),
            MA => v_ma, RA => v_ra, DOT => v_dot, DE => v_de, CURSOR => v_cursor,
            HS => v_hs, VS => v_vs, HDE => v_hde, FRAME => v_frame,
            MON_R1 => crtc_r1, MON_R10 => crtc_r10, MON_CURSOR => crtc_cursor);

    -- mode register and output enables
    process (clk) begin
        if rising_edge(clk) then
            phi_q <= PHI_OS;
            if wr = '1' and mode_sel = '1' then mode_r <= DI(2 downto 0); end if;
            rom_oe   <= rom_sel;
            user_oe  <= user_sel and RW;
            color_oe <= color_sel and RW;
            graph_oe <= graph_sel and RW;
            text_oe  <= text_sel and RW;

            if RESET = '1' then
                mode_r <= (others => '0');
            end if;
        end if;
    end process;

    DO <= rom_q   when rom_oe = '1' else
          text_q  when text_oe = '1' else
          color_q when color_oe = '1' else
          graph_q when graph_oe = '1' else
          user_q  when user_oe = '1' else
          crtc_q  when crtc_oe = '1' else (others => '0');
    DOE <= rom_oe or text_oe or color_oe or graph_oe or user_oe or crtc_oe;

    mode <= mode_r;
end architecture;
