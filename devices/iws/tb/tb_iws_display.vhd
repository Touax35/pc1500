-- SPDX-License-Identifier: GPL-3.0-or-later
-- Frames of the IWS video: iws_video filled over its bus, iws_display, one PPM
-- file a frame (iws_80.ppm, iws_40.ppm) in the run directory. nano1500/tools/test_iws_display.py
-- checks the pixels.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use std.textio.all;

entity tb_iws_display is end entity;

architecture sim of tb_iws_display is
    signal clk, vclk, phi : std_logic := '0';
    signal rst : std_logic := '1';
    signal ad : std_logic_vector(15 downto 0) := x"0000";
    signal di : std_logic_vector(7 downto 0) := x"00";
    signal me1 : std_logic := '0';
    signal rw : std_logic := '1';
    signal cell : std_logic_vector(10 downto 0);
    signal fa : std_logic_vector(12 downto 0);
    signal ua : std_logic_vector(11 downto 0);
    signal vt, vc, vg, vf, vu : std_logic_vector(7 downto 0);
    signal mode : std_logic_vector(2 downto 0);
    signal ma : std_logic_vector(13 downto 0);
    signal ra : std_logic_vector(4 downto 0);
    signal dot : std_logic_vector(2 downto 0);
    signal tde, cur, ths, tvs, hde, tick : std_logic;
    signal rgb : std_logic_vector(23 downto 0);
    signal hs, vs, de : std_logic;
    type bytes_t is array (natural range <>) of natural;
begin
    clk <= not clk after 18 ns;
    vclk <= not vclk after 7 ns;
    phi <= not phi after 100 ns;

    card : entity work.iws_video
        port map (clk => clk, RESET => rst, PHI_OS => phi, AD => ad, DI => di, DO => open, DOE => open,
                  ME1 => me1, RW => rw, DME0 => '0', PV => '0',
                  vclk => vclk, vrst => rst, v_cell => cell, v_text => vt, v_color => vc, v_graph => vg,
                  v_font_a => fa, v_font_d => vf, v_user_a => ua, v_user_d => vu,
                  mode => mode, v_ma => ma, v_ra => ra, v_dot => dot, v_de => tde, v_cursor => cur,
                  v_hs => ths, v_vs => tvs, v_hde => hde, v_frame => tick,
                  crtc_r1 => open, crtc_r10 => open, crtc_cursor => open);

    video : entity work.iws_display
        port map (clk => vclk, v_cell => cell, v_text => vt, v_color => vc, v_graph => vg,
                  v_font_a => fa, v_font_d => vf, v_user_a => ua, v_user_d => vu,
                  mode => mode, v_ma => ma, v_ra => ra, v_dot => dot, v_de => tde, v_cursor => cur,
                  v_hs => ths, v_vs => tvs, v_hde => hde, v_frame => tick,
                  rgb => rgb, hs => hs, vs => vs, de => de);

    process
        procedure write(a : natural; d : natural) is
        begin
            wait until falling_edge(phi);
            ad <= std_logic_vector(to_unsigned(a, 16)); me1 <= '1'; rw <= '0';
            di <= std_logic_vector(to_unsigned(d, 8));
            wait until falling_edge(phi);
            me1 <= '0'; rw <= '1';
        end procedure;
        procedure crtc(n, d : natural) is
        begin
            write(16#7800#, n); write(16#7801#, d);
        end procedure;
        procedure print(cols, row, col : natural; s : string; color : natural) is
        begin
            for i in s'range loop
                write(16#7000# + row * cols + col + i - s'low, character'pos(s(i)));
                write(16#6000# + row * cols + col + i - s'low, color);
            end loop;
        end procedure;
        -- one frame, from the first pixel after a vertical blanking
        procedure dump(name : string) is
            type bin_t is file of character;
            file f : bin_t;
            constant HDR : string := "P6" & LF & "1280 720" & LF & "255" & LF;
            variable n : natural := 0;
        begin
            -- the registers are taken at a frame_tick: wait for the second one
            wait until rising_edge(tick);
            wait until rising_edge(tick);
            file_open(f, name, write_mode);
            for i in HDR'range loop write(f, HDR(i)); end loop;
            while n < 1280 * 720 loop
                wait until rising_edge(vclk);
                if de = '1' then
                    write(f, character'val(to_integer(unsigned(rgb(23 downto 16)))));
                    write(f, character'val(to_integer(unsigned(rgb(15 downto 8)))));
                    write(f, character'val(to_integer(unsigned(rgb(7 downto 0)))));
                    n := n + 1;
                end if;
            end loop;
            file_close(f);
        end procedure;
    begin
        wait for 1 us; rst <= '0';
        -- the CRT controller as the ROM sets it for 80 columns
        crtc(1, 80); crtc(6, 25); crtc(9, 10); crtc(10, 16#80#); crtc(11, 7);
        crtc(12, 16#70#); crtc(13, 0);
        for i in 0 to 1999 loop write(16#7000# + i, 0); write(16#6000# + i, 0); write(16#6800# + i, 0); end loop;
        for i in 0 to 15 loop write(16#5000# + i, 0); end loop;
        -- user character 1: the bracket of the IWS manual (errata, page 1)
        write(16#5010#, 255);
        for i in 1 to 8 loop write(16#5010# + i, 128); end loop;
        write(16#5019#, 255);
        print(80, 0, 0, "SHARP PC-1500 (A) VIDEO-INTERFACE", 0);          -- default colors
        print(80, 0, 70, "TOP RIGHT!", 0);
        print(80, 2, 0, "BLUE BACKGROUND", 16#17#);
        print(80, 3, 0, "RED ON BLACK", 16#04#);
        print(80, 4, 0, "BRIGHT", 16#0F#);
        print(80, 24, 0, "LAST ROW", 0);
        print(80, 24, 79, "Z", 0);
        write(16#6800# + 6 * 80, 1);                                      -- graphics alone
        write(16#6800# + 6 * 80 + 2, 1); write(16#7000# + 6 * 80 + 2, 65); -- graphics over "A"
        for i in 0 to 255 loop write(16#7000# + 10 * 80 + i, i); end loop;
        crtc(14, 16#70#); crtc(15, 40);                                   -- cursor at row 0, col 40
        dump("iws_80.ppm");
        -- 40 columns, inverse, character set 2
        crtc(1, 40);
        write(16#D400#, 7);
        dump("iws_40.ppm");
        finish;
    end process;
end architecture;
