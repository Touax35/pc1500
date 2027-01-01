-- SPDX-License-Identifier: GPL-3.0-or-later
-- MC6845 (components/rtl/MC6845.vhd): the registers on the bus, then whole frames. A monitor
-- measures the sync and compares each pixel with the position that the registers ask for.
-- The HDMI mode is a small one (200 x 120 pixels), to keep the run short.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_mc6845 is end entity;

architecture sim of tb_mc6845 is
    constant HA : natural := 200; constant HF : natural := 11; constant HSW : natural := 7; constant HB : natural := 22;
    constant VA : natural := 120; constant VF : natural := 3;  constant VSW : natural := 4; constant VB : natural := 9;
    constant HT : natural := HA + HF + HSW + HB;
    constant VT : natural := VA + VF + VSW + VB;
    constant TOP : natural := 10;                          -- Y0
    signal clk, vclk : std_logic := '0';
    signal reset, rs, e_en, wide : std_logic := '0';
    signal csn, rwn, vrst : std_logic := '1';
    signal di, do, do2 : std_logic_vector(7 downto 0) := x"00";
    signal doe, doe2 : std_logic;
    signal ma : std_logic_vector(13 downto 0);
    signal ra : std_logic_vector(4 downto 0);
    signal dot : std_logic_vector(2 downto 0);
    signal de, cur, hs, vs, hde, frame : std_logic;
    signal m1 : std_logic_vector(7 downto 0);
    signal m10, m10b : std_logic_vector(6 downto 0);
    signal mc : std_logic_vector(13 downto 0);
begin
    clk  <= not clk after 18 ns;
    vclk <= not vclk after 7 ns;

    dut : entity work.MC6845
        generic map (H_ACTIVE => HA, H_FRONT => HF, H_SYNC => HSW, H_BACK => HB,
                     V_ACTIVE => VA, V_FRONT => VF, V_SYNC => VSW, V_BACK => VB, Y0 => TOP)
        port map (clk => clk, RESET => reset, CSn => csn, RS => rs, RWn => rwn, E_EN => e_en, DI => di,
                  DO => do, DOE => doe, vclk => vclk, vrst => vrst, WIDE => wide, MA => ma, RA => ra,
                  DOT => dot, DE => de, CURSOR => cur, HS => hs, VS => vs, HDE => hde, FRAME => frame,
                  MON_R1 => m1, MON_R10 => m10, MON_CURSOR => mc);

    -- the same bus, with RESET_CURSOR_OFF
    dut2 : entity work.MC6845
        generic map (RESET_CURSOR_OFF => true)
        port map (clk => clk, RESET => reset, CSn => csn, RS => rs, RWn => rwn, E_EN => e_en, DI => di,
                  DO => do2, DOE => doe2, vclk => vclk, vrst => vrst, WIDE => wide, MA => open, RA => open,
                  DOT => open, DE => open, CURSOR => open, HS => open, VS => open, HDE => open, FRAME => open,
                  MON_R1 => open, MON_R10 => m10b, MON_CURSOR => open);

    process
        variable fails : natural := 0;
        procedure check(ok : boolean; msg : string) is
        begin
            if ok then report "PASS: " & msg; else fails := fails + 1; report "FAIL: " & msg; end if;
        end procedure;
        procedure write(s : std_logic; d : natural) is
        begin
            wait until falling_edge(clk);
            csn <= '0'; rs <= s; rwn <= '0'; di <= std_logic_vector(to_unsigned(d, 8));
            wait until falling_edge(clk); e_en <= '1';
            wait until falling_edge(clk); e_en <= '0';
            csn <= '1'; rwn <= '1';
        end procedure;
        procedure reg(n, d : natural) is
        begin
            write('0', n); write('1', d);
        end procedure;
        procedure read(n : natural; want : std_logic_vector(7 downto 0); msg : string) is
        begin
            write('0', n);
            wait until falling_edge(clk);
            csn <= '0'; rs <= '1'; rwn <= '1';
            wait until falling_edge(clk); wait until falling_edge(clk);
            check(doe = '1' and do = want, msg & " (got " & to_hstring(do) & ")");
            csn <= '1';
            wait until falling_edge(clk);
        end procedure;

        -- Checks one whole frame against the registers that it gets as parameters. cur_on: the
        -- cursor is visible in this frame.
        procedure frame_check(msg : string; cols, rows, lines, start, cursor, c0, c1 : natural;
                              cur_on : boolean; w : natural) is
            variable bad, bad_sync, n : natural := 0;
            variable fx, fy, col, row, l, a : natural;
            variable text, c : boolean;
        begin
            wait until rising_edge(vclk) and frame = '1';
            -- FRAME is high in the first pixel of line VA
            for i in 0 to HT * VT - 1 loop
                fx := i mod HT; fy := (i / HT + VA) mod VT;
                if (hde = '1') /= (fx < HA and fy < VA)
                   or (hs = '1') /= (fx >= HA + HF and fx < HA + HF + HSW)
                   or (vs = '1') /= (fy >= VA + VF and fy < VA + VF + VSW)
                   or (frame = '1') /= (i = 0) then bad_sync := bad_sync + 1; end if;
                text := false;
                if fx < HA and fy >= TOP then
                    col := fx / (8 * w); row := (fy - TOP) / (2 * lines); l := ((fy - TOP) / 2) mod lines;
                    text := col < cols and row < rows;
                end if;
                if (de = '1') /= text then bad := bad + 1; end if;
                if text then
                    a := (start + row * cols + col) mod 16384;
                    c := cur_on and a = cursor and l >= c0 and l <= c1;
                    if to_integer(unsigned(ma)) /= a or to_integer(unsigned(ra)) /= l
                       or to_integer(unsigned(dot)) /= (fx / w) mod 8 or (cur = '1') /= c then bad := bad + 1; end if;
                    n := n + 1;
                elsif cur = '1' then bad := bad + 1;
                end if;
                if i /= HT * VT - 1 then wait until rising_edge(vclk); end if;
            end loop;
            check(bad_sync = 0, msg & ": HDMI timing");
            check(bad = 0 and n > 0, msg & ": MA, RA, DOT, DE, CURSOR (" & natural'image(bad) & " pixels differ)");
        end procedure;
        procedure settle is                                -- a frame starts with the new registers
        begin
            wait for 200 ns;
            wait until rising_edge(vclk) and frame = '1';
        end procedure;
        -- Counts the frames with a cursor in 64 frames, and the changes between on and off
        procedure blink(msg : string; want_on, want_changes : natural) is
            variable on_n, changes : natural := 0;
            variable seen, last : boolean := false;
        begin
            settle;
            for i in 0 to 64 loop
                seen := false;
                loop
                    wait until rising_edge(vclk);
                    if cur = '1' then seen := true; end if;
                    exit when frame = '1';
                end loop;
                if i > 0 then
                    if seen then on_n := on_n + 1; end if;
                    if seen /= last then changes := changes + 1; end if;
                end if;
                last := seen;
            end loop;
            check(on_n = want_on and changes = want_changes, msg & " (" & natural'image(on_n) & " of 64 frames, "
                  & natural'image(changes) & " changes)");
        end procedure;
    begin
        wait for 200 ns; vrst <= '0';
        -- bus
        check(m1 = x"50" and m10 = "0100000", "start values: 80 columns, cursor off");
        check(doe = '0', "no data without CSn");
        for n in 0 to 31 loop reg(n, 255); end loop;
        check(m1 = x"FF" and m10 = "1111111" and mc = "11" & x"FFF", "register widths of R1, R10, R14 and R15");
        read(14, x"3F", "R14 reads 6 bits"); read(15, x"FF", "R15 reads 8 bits");
        for n in 0 to 31 loop
            if n /= 14 and n /= 15 then read(n, x"00", "register " & natural'image(n) & " reads 0"); end if;
        end loop;
        write('0', 16#EE#); write('1', 16#12#);
        read(14, x"12", "the address register has 5 bits");
        write('0', 14);
        wait until falling_edge(clk); csn <= '0'; rs <= '1'; rwn <= '0'; di <= x"21";
        wait until falling_edge(clk); wait until falling_edge(clk);
        check(doe = '0', "no data during a write");
        csn <= '1'; e_en <= '1'; wait until falling_edge(clk); e_en <= '0'; rwn <= '1';
        read(14, x"12", "no write without E, nor without CSn");

        -- frames: 10 x 5 cells of 9 lines at address 3FF0H, so MA also wraps
        reg(1, 10); reg(6, 5); reg(9, 8); reg(10, 2); reg(11, 4);
        reg(12, 16#3F#); reg(13, 16#F0#); reg(14, 0); reg(15, 7);        -- cursor at cell 23
        settle;
        frame_check("10 x 5", 10, 5, 9, 16#3FF0#, 7, 2, 4, true, 2);
        for n in 0 to 8 loop
            if n /= 1 and n /= 6 then reg(n, 1 + n); end if;
        end loop;
        settle;
        frame_check("R0, R2 to R5, R7, R8 have no effect", 10, 5, 9, 16#3FF0#, 7, 2, 4, true, 2);
        reg(9, 0); reg(10, 0); reg(11, 0); reg(12, 1); reg(13, 0); reg(14, 1); reg(15, 0); settle;
        frame_check("rows of one line, cursor in the first cell", 10, 5, 1, 256, 256, 0, 0, true, 2);
        reg(1, 5); reg(9, 10); reg(10, 8); reg(11, 31); reg(15, 24); wide <= '1'; settle;
        frame_check("WIDE, cursor in the last cell", 5, 5, 11, 256, 280, 8, 31, true, 4);
        wide <= '0'; reg(1, 80); reg(6, 25); settle;
        frame_check("80 x 25 is cut off at the edges", 80, 25, 11, 256, 280, 8, 31, true, 2);
        reg(1, 10); reg(6, 5); reg(10, 5); reg(11, 4); settle;
        frame_check("no cursor when its end is before its start", 10, 5, 11, 256, 280, 5, 4, false, 2);

        -- a change in the middle of a frame is not seen before the next one
        reg(10, 0); reg(11, 10); settle;
        wait until rising_edge(vclk) and de = '1';
        reg(12, 2); wait for 200 ns;
        wait until rising_edge(vclk) and de = '1';
        check(ma(13 downto 8) = "000001", "a new start address waits for the blanking");
        frame_check("the next frame has it", 10, 5, 11, 512, 280, 0, 10, true, 2);

        -- cursor modes (table 4). The frame counter has run, so a blink can start anywhere.
        reg(14, 2); reg(15, 3);
        reg(10, 16#00#); blink("cursor mode 00, steady", 64, 0);
        reg(10, 16#20#); blink("cursor mode 01, off", 0, 0);
        reg(10, 16#40#); blink("cursor mode 10, period 16 frames", 32, 8);
        reg(10, 16#60#); blink("cursor mode 11, period 32 frames", 32, 4);

        reg(1, 0); settle;
        wait until rising_edge(vclk) and de = '1' for 2 * HT * VT * 14 ns;
        check(de = '0', "R1 = 0 shows nothing");
        reg(1, 10); reg(6, 0); settle;
        wait until rising_edge(vclk) and de = '1' for 2 * HT * VT * 14 ns;
        check(de = '0', "R6 = 0 shows nothing");
        reg(6, 5);

        -- resets
        reg(1, 10); reg(10, 3); settle;
        reset <= '1'; wait for 200 ns; reset <= '0'; wait for 100 ns;
        check(m1 = x"0A" and m10 = "0000011" and mc = "00" & x"203", "RESET keeps the registers");
        check(m10b = "0100000", "RESET_CURSOR_OFF: RESET turns the cursor off");
        frame_check("after RESET", 10, 5, 11, 512, 515, 3, 10, true, 2);
        wait for 5 us;
        wait until falling_edge(vclk); vrst <= '1';
        wait until falling_edge(vclk); wait until falling_edge(vclk);
        check(hde = '1' and de = '0' and hs = '0' and vs = '0', "vrst holds the counters at the first pixel");
        vrst <= '0';
        frame_check("after vrst", 10, 5, 11, 512, 515, 3, 10, true, 2);

        if fails = 0 then report "ALL CHECKS PASSED"; else report "CHECKS FAILED"; end if;
        finish;
    end process;
end architecture;
