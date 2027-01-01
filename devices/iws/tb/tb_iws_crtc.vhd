-- SPDX-License-Identifier: GPL-3.0-or-later
-- Pictures of the IWS card for any register values of its CRT controller. The bench reads
-- "script.txt" in the run directory and writes one PPM file for each frame that the script
-- asks for. nano1500/tools/test_iws_crtc.py writes the scripts and checks the pixels.
--
--   W addr data   a write in ME1, both decimal
--   F n           start to record the next frame that has all writes so far, as frame<n>.ppm
--   Y line        wait until the record has reached this line of the picture
--   E             wait for the end of the record
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use std.textio.all;

entity tb_iws_crtc is end entity;

architecture sim of tb_iws_crtc is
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
    signal frame_no : natural := 0;
    signal go, busy : boolean := false;
    signal line_no : natural := 0;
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

    -- writes the frame after the next vertical blanking
    recorder : process
        type bin_t is file of character;
        file f : bin_t;
        constant HDR : string := "P6" & LF & "1280 720" & LF & "255" & LF;
        variable n : natural;
    begin
        wait until go;
        busy <= true; line_no <= 0;
        wait until rising_edge(tick);
        file_open(f, "frame" & natural'image(frame_no) & ".ppm", write_mode);
        for i in HDR'range loop write(f, HDR(i)); end loop;
        n := 0;
        while n < 1280 * 720 loop
            wait until rising_edge(vclk);
            if de = '1' then
                write(f, character'val(to_integer(unsigned(rgb(23 downto 16)))));
                write(f, character'val(to_integer(unsigned(rgb(15 downto 8)))));
                write(f, character'val(to_integer(unsigned(rgb(7 downto 0)))));
                n := n + 1;
                if n mod 1280 = 0 then line_no <= n / 1280; end if;
            end if;
        end loop;
        file_close(f);
        busy <= false;
    end process;

    stimulus : process
        file s : text open read_mode is "script.txt";
        variable l : line;
        variable op : character;
        variable a, d : natural;
    begin
        wait for 1 us; rst <= '0';
        while not endfile(s) loop
            readline(s, l);
            read(l, op);
            case op is
                when 'W' =>
                    read(l, a); read(l, d);
                    wait until falling_edge(phi);
                    ad <= std_logic_vector(to_unsigned(a, 16)); me1 <= '1'; rw <= '0';
                    di <= std_logic_vector(to_unsigned(d, 8));
                    wait until falling_edge(phi);
                    me1 <= '0'; rw <= '1';
                when 'F' =>
                    read(l, a);
                    wait for 400 ns;                       -- the writes reach the video clock
                    frame_no <= a; go <= true;
                    wait until busy;
                    go <= false;
                when 'Y' =>
                    read(l, a);
                    if line_no < a then wait until line_no >= a; end if;
                when 'E' =>
                    if busy then wait until not busy; end if;
                when others =>
                    report "unknown line in script.txt" severity failure;
            end case;
        end loop;
        report "SCRIPT DONE";
        finish;
    end process;
end architecture;
