-- SPDX-License-Identifier: GPL-3.0-or-later
-- The IWS Video Interface on the 60-pin connector of the PC-1500. Specification:
-- ../doc/SPECIFICATION.md.
--
--   8000-9FFF  ME0  ROM, 8 KB, visible when PV = 0
--   5000-5FFF  ME1  user character RAM, 16 bytes a character
--   6000-67FF  ME1  color RAM, one byte a cell: background, foreground (IRGB)
--   6800-6FFF  ME1  graphics RAM, one user character code a cell
--   7000-77FF  ME1  video RAM, one character code a cell
--   7800-7FFF  ME1  6845 CRT controller: even = register select, odd = data
--   D400-D4FF  ME1  mode register: bit 0 = 40 columns, 1 = inverse, 2 = character set 2
--
-- This is the bus side and the memories. The picture is made outside, through the
-- second port of the memories (vclk). clk is the FPGA clock, PHI_OS the clock of
-- the CPU bus. Each RAM has one port on each clock and maps to one block RAM.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.iws_rom_pkg.all;

entity iws_video is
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
        v_cell    : in  std_logic_vector(10 downto 0); -- cell address: video, color and graphics RAM
        v_text    : out std_logic_vector(7 downto 0);
        v_color   : out std_logic_vector(7 downto 0);
        v_graph   : out std_logic_vector(7 downto 0);
        v_font_a  : in  std_logic_vector(12 downto 0); -- set, code, scan line
        v_font_d  : out std_logic_vector(7 downto 0);
        v_user_a  : in  std_logic_vector(11 downto 0); -- code, scan line
        v_user_d  : out std_logic_vector(7 downto 0);
        -- registers (clk domain)
        mode      : out std_logic_vector(2 downto 0);  -- D400: set 2, inverse, 40 columns
        crtc_r1   : out std_logic_vector(7 downto 0);  -- columns shown
        crtc_r6   : out std_logic_vector(6 downto 0);  -- rows shown
        crtc_r9   : out std_logic_vector(4 downto 0);  -- scan lines of a row, less 1
        crtc_r10  : out std_logic_vector(6 downto 0);  -- cursor mode and first scan line
        crtc_r11  : out std_logic_vector(4 downto 0);  -- cursor last scan line
        crtc_start  : out std_logic_vector(13 downto 0); -- R12, R13
        crtc_cursor : out std_logic_vector(13 downto 0)  -- R14, R15
    );
end entity;

architecture rtl of iws_video is
    type ram2k_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    type ram4k_t is array (0 to 4095) of std_logic_vector(7 downto 0);
    signal text_ram, color_ram, graph_ram : ram2k_t := (others => (others => '0'));
    signal user_ram : ram4k_t := (others => (others => '0'));

    signal text_q, color_q, graph_q, user_q, rom_q, reg_q : std_logic_vector(7 downto 0);
    signal rom_sel, text_sel, color_sel, graph_sel, user_sel, crtc_sel, mode_sel : std_logic;
    signal rom_oe, text_oe, color_oe, graph_oe, user_oe, reg_oe : std_logic := '0';
    signal text_we, color_we, graph_we, user_we, wr : std_logic;
    signal phi_q : std_logic := '0';

    signal idx : unsigned(4 downto 0) := (others => '0');
    signal mode_r : std_logic_vector(2 downto 0) := (others => '0');
    signal r1  : std_logic_vector(7 downto 0) := x"50";
    signal r6  : std_logic_vector(6 downto 0) := "0011001";   -- 25
    signal r9  : std_logic_vector(4 downto 0) := "01010";     -- 10
    signal r10 : std_logic_vector(6 downto 0) := "0100000";   -- cursor off
    signal r11 : std_logic_vector(4 downto 0) := (others => '0');
    signal r12, r14 : std_logic_vector(5 downto 0) := (others => '0');
    signal r13, r15 : std_logic_vector(7 downto 0) := (others => '0');
begin
    rom_sel   <= '1' when AD(15 downto 13) = "100" and ME1 = '0' and PV = '0' and DME0 = '1' and RW = '1' else '0';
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
    process (clk) begin
        if rising_edge(clk) then rom_q <= IWS_ROM(to_integer(unsigned(AD(12 downto 0)))); end if;
    end process;

    -- display port of the memories
    process (vclk) begin
        if rising_edge(vclk) then
            v_text   <= text_ram(to_integer(unsigned(v_cell)));
            v_color  <= color_ram(to_integer(unsigned(v_cell)));
            v_graph  <= graph_ram(to_integer(unsigned(v_cell)));
            v_font_d <= IWS_FONT(to_integer(unsigned(v_font_a)));
            v_user_d <= user_ram(to_integer(unsigned(v_user_a)));
        end if;
    end process;

    -- registers
    process (clk) begin
        if rising_edge(clk) then
            phi_q <= PHI_OS;
            if wr = '1' and mode_sel = '1' then mode_r <= DI(2 downto 0); end if;
            if wr = '1' and crtc_sel = '1' then
                if AD(0) = '0' then
                    idx <= unsigned(DI(4 downto 0));
                else
                    case to_integer(idx) is
                        when 1  => r1  <= DI;
                        when 6  => r6  <= DI(6 downto 0);
                        when 9  => r9  <= DI(4 downto 0);
                        when 10 => r10 <= DI(6 downto 0);
                        when 11 => r11 <= DI(4 downto 0);
                        when 12 => r12 <= DI(5 downto 0);
                        when 13 => r13 <= DI;
                        when 14 => r14 <= DI(5 downto 0);
                        when 15 => r15 <= DI;
                        when others => null;   -- the sync timing is fixed by the HDMI mode
                    end case;
                end if;
            end if;
            -- Read back: R14 and R15. The light pen (R16, R17) reads 0: there is none.
            reg_q <= (others => '0');
            if AD(0) = '1' then
                case to_integer(idx) is
                    when 14 => reg_q <= "00" & r14;
                    when 15 => reg_q <= r15;
                    when others => null;
                end case;
            end if;
            rom_oe   <= rom_sel;
            user_oe  <= user_sel and RW;
            color_oe <= color_sel and RW;
            graph_oe <= graph_sel and RW;
            text_oe  <= text_sel and RW;
            reg_oe   <= crtc_sel and RW;

            if RESET = '1' then
                mode_r <= (others => '0');
                r10 <= "0100000";
            end if;
        end if;
    end process;

    DO <= rom_q   when rom_oe = '1' else
          text_q  when text_oe = '1' else
          color_q when color_oe = '1' else
          graph_q when graph_oe = '1' else
          user_q  when user_oe = '1' else
          reg_q   when reg_oe = '1' else (others => '0');
    DOE <= rom_oe or text_oe or color_oe or graph_oe or user_oe or reg_oe;

    mode        <= mode_r;
    crtc_r1     <= r1;
    crtc_r6     <= r6;
    crtc_r9     <= r9;
    crtc_r10    <= r10;
    crtc_r11    <= r11;
    crtc_start  <= r12 & r13;
    crtc_cursor <= r14 & r15;
end architecture;
