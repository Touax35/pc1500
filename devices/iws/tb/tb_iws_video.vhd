-- SPDX-License-Identifier: GPL-3.0-or-later
-- The bus side of iws_video: address decode, the memories on both ports, the CRT
-- controller registers and the mode register.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.iws_rom_pkg.all;

entity tb_iws_video is end entity;

architecture sim of tb_iws_video is
    signal clk, vclk, phi, reset : std_logic := '0';
    signal ad : std_logic_vector(15 downto 0) := x"0000";
    signal di, do : std_logic_vector(7 downto 0) := x"00";
    signal me1, pv, dme0 : std_logic := '0';
    signal rw : std_logic := '1';
    signal doe : std_logic;
    signal cell : std_logic_vector(10 downto 0) := (others => '0');
    signal fa : std_logic_vector(12 downto 0) := (others => '0');
    signal ua : std_logic_vector(11 downto 0) := (others => '0');
    signal vt, vc, vg, vf, vu : std_logic_vector(7 downto 0);
    signal mode : std_logic_vector(2 downto 0);
    signal r1 : std_logic_vector(7 downto 0);
    signal r6, r10 : std_logic_vector(6 downto 0);
    signal r9, r11 : std_logic_vector(4 downto 0);
    signal start, cursor : std_logic_vector(13 downto 0);
begin
    clk <= not clk after 18 ns;
    vclk <= not vclk after 7 ns;
    phi <= not phi after 385 ns;

    dut : entity work.iws_video
        port map (clk => clk, RESET => reset, PHI_OS => phi, AD => ad, DI => di, DO => do, DOE => doe,
                  ME1 => me1, RW => rw, DME0 => dme0, PV => pv,
                  vclk => vclk, v_cell => cell, v_text => vt, v_color => vc, v_graph => vg,
                  v_font_a => fa, v_font_d => vf, v_user_a => ua, v_user_d => vu,
                  mode => mode, crtc_r1 => r1, crtc_r6 => r6, crtc_r9 => r9, crtc_r10 => r10,
                  crtc_r11 => r11, crtc_start => start, crtc_cursor => cursor);

    process
        variable fails : natural := 0;
        procedure check(ok : boolean; msg : string) is
        begin
            if ok then report "PASS: " & msg; else fails := fails + 1; report "FAIL: " & msg; end if;
        end procedure;
        -- A bus cycle: the address is stable over a rising edge of PHI_OS
        procedure cycle(a : std_logic_vector(15 downto 0); m1, r : std_logic; d : std_logic_vector(7 downto 0) := x"00") is
        begin
            wait until falling_edge(phi);
            ad <= a; me1 <= m1; rw <= r; di <= d; dme0 <= not m1;
            wait until rising_edge(phi);
            wait until falling_edge(phi);
        end procedure;
        procedure finish_cycle is
        begin
            me1 <= '0'; dme0 <= '0'; rw <= '1'; ad <= x"0000"; wait for 80 ns;
        end procedure;
        procedure read(a : std_logic_vector(15 downto 0); m1 : std_logic; want : std_logic_vector(7 downto 0); msg : string) is
        begin
            cycle(a, m1, '1');
            check(doe = '1' and do = want, msg & " (got " & to_hstring(do) & ")");
            finish_cycle;
        end procedure;
        procedure silent(a : std_logic_vector(15 downto 0); m1, r : std_logic; msg : string) is
        begin
            cycle(a, m1, r);
            check(doe = '0', msg);
            finish_cycle;
        end procedure;
        procedure write(a : std_logic_vector(15 downto 0); d : std_logic_vector(7 downto 0)) is
        begin
            cycle(a, '1', '0', d);
            finish_cycle;
        end procedure;
        procedure crtc(n : natural; d : std_logic_vector(7 downto 0)) is
        begin
            write(x"7800", std_logic_vector(to_unsigned(n, 8)));
            write(x"7801", d);
        end procedure;
    begin
        reset <= '1'; wait for 2 us; reset <= '0'; wait for 1 us;

        read(x"8000", '0', x"55", "ROM, table marker");
        read(x"9FFF", '0', IWS_ROM(16#1FFF#), "ROM, last byte");
        pv <= '1';
        silent(x"8000", '0', '1', "ROM hidden while PV = 1");
        pv <= '0';
        silent(x"8000", '0', '0', "a write to the ROM is not answered");
        silent(x"A000", '0', '1', "nothing at A000 in ME0");
        silent(x"7000", '0', '1', "no video RAM in ME0");

        write(x"5000", x"11"); write(x"5FFF", x"22"); write(x"6000", x"33"); write(x"67FF", x"44");
        write(x"6800", x"55"); write(x"6FFF", x"66"); write(x"7000", x"77"); write(x"77FF", x"88");
        read(x"5000", '1', x"11", "character RAM, first"); read(x"5FFF", '1', x"22", "character RAM, last");
        read(x"6000", '1', x"33", "color RAM, first");     read(x"67FF", '1', x"44", "color RAM, last");
        read(x"6800", '1', x"55", "graphics RAM, first");  read(x"6FFF", '1', x"66", "graphics RAM, last");
        read(x"7000", '1', x"77", "video RAM, first");     read(x"77FF", '1', x"88", "video RAM, last");

        silent(x"3000", '1', '1', "nothing at 3000 in ME1");
        silent(x"4FFF", '1', '1', "nothing at 4FFF in ME1");
        silent(x"D400", '1', '1', "the mode register is not read");
        silent(x"F00A", '1', '1', "the LH5810 of the PC-1500 is left alone");
        write(x"3000", x"EE");
        read(x"7000", '1', x"77", "a write to 3000 does not reach the video RAM");

        -- display port
        cell <= (others => '0'); ua <= x"000"; fa <= "0" & x"41" & x"1"; wait for 40 ns;
        check(vt = x"77" and vc = x"33" and vg = x"55", "display port, first cell");
        check(vu = x"11", "display port, character RAM");
        check(vf = IWS_FONT(16#411#), "display port, font");
        cell <= (others => '1'); ua <= (others => '1'); wait for 40 ns;
        check(vt = x"88" and vc = x"44" and vg = x"66" and vu = x"22", "display port, last cell");

        write(x"D400", x"05");
        check(mode = "101", "mode register");
        crtc(1, x"28"); crtc(6, x"19"); crtc(9, x"0A"); crtc(10, x"C0"); crtc(11, x"07");
        crtc(12, x"70"); crtc(13, x"00"); crtc(14, x"72"); crtc(15, x"34");
        check(r1 = x"28" and r6 = "0011001" and r9 = "01010", "CRTC R1, R6, R9");
        check(r10 = "1000000" and r11 = "00111", "CRTC R10, R11");
        check(start = "110000" & x"00" and cursor = "110010" & x"34", "CRTC R12-R15");
        write(x"7800", x"0E"); read(x"7801", '1', x"32", "CRTC R14 read back");
        write(x"7800", x"10"); read(x"7801", '1', x"00", "light pen reads 0");

        reset <= '1'; wait for 1 us; reset <= '0'; wait for 1 us;
        check(mode = "000" and r10 = "0100000", "reset: mode 0, cursor off");

        if fails = 0 then report "ALL CHECKS PASSED"; else report "CHECKS FAILED"; end if;
        finish;
    end process;
end architecture;
