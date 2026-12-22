-- SPDX-License-Identifier: GPL-3.0-or-later
-- Test of the whole device: VC1541, vc_port (the test port), the card model, and iec_check on the bus.
-- It runs a script that tools/test_dos.py --rtl made, through the registers of the test port:
--   L n       a list with n bus operations follows. After the list the testbench writes one line to
--             OUTF: 0 or 1 for an error, then the received bytes
--   O op d    one operation of iec_host
--   I a b     images of the two drives
-- Run: tools/test.sh dos
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_vc1541 is
    generic (SPEED : positive := 9; LIMIT : positive := 100; SCRIPT, OUTF, IMG, IMG_OUT : string);
end entity;

architecture sim of tb_vc1541 is
    signal clk, rst : std_logic := '1';
    signal done : boolean := false;
    signal atn, ck, dt, res, ha, hc, hd, hr, dc, dd : std_logic := '0';
    signal sa : std_logic_vector(14 downto 0) := (others => '0');
    signal sw, ssel, iwe : std_logic := '0';
    signal sd, sq, i0, i1 : std_logic_vector(7 downto 0) := x"00";
    signal lamps : std_logic_vector(4 downto 0);
    signal sck, cs, mosi, miso, save : std_logic := '0';
    signal nrd, nwr, badsd, bad, bytes : natural;
begin
    clk <= not clk after 18.518 ns when not done;
    atn <= not ha; ck <= not (hc or dc); dt <= not (hd or dd); res <= not hr;
    u : entity work.VC1541 generic map (27000000, SPEED, 2700)
        port map (clk, rst, atn, ck, dt, res, dc, dd, sck, cs, mosi, miso, i0, i1, iwe, lamps);
    p : entity work.vc_port generic map (27000000, SPEED)
        port map (clk, rst, sa, sw, sd, sq, ssel, i0, i1, iwe, lamps, ck, dt, ha, hc, hd, hr);
    c : entity work.sd_card generic map (IMG, IMG_OUT, 3072) port map (cs, sck, mosi, miso, '1', save, nrd, nwr, badsd);
    k : entity work.iec_check generic map (SPEED) port map (atn, ck, dt, res, bad, bytes);

    process
        file f, g : text;
        variable l, o : line;
        variable ch : character;
        variable n, a, b, got, avail, lists : natural := 0;
        variable v : std_logic_vector(7 downto 0);
        procedure wr (ad, d : natural) is begin
            sa <= std_logic_vector(to_unsigned(ad - 16#8000#, 15)); sd <= std_logic_vector(to_unsigned(d, 8)); sw <= '1';
            wait until rising_edge(clk); sw <= '0';
        end procedure;
        procedure rd (ad : natural) is begin
            sa <= std_logic_vector(to_unsigned(ad - 16#8000#, 15));
            wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns; v := sq;
            assert ssel = '1' report "FAIL: address not selected" severity error;
        end procedure;
        variable busy : boolean;
        variable e : natural;
        variable t0 : time;
    begin
        file_open(f, SCRIPT, read_mode); file_open(g, OUTF, write_mode);
        wait for 2 us; wait until rising_edge(clk); rst <= '0'; wait for 100 us;
        while not endfile(f) loop
            readline(f, l); read(l, ch); read(l, a);
            if ch = 'I' then
                read(l, b); wr(16#8207#, a); wr(16#8208#, b); wait for 200 us;
            else
                -- the drive needs about 15 us to use the last byte under ATN, also with SPEED > 1
                wait for 50 us; n := a; lists := lists + 1;
                for i in 0 to n - 1 loop
                    readline(f, l); read(l, ch); read(l, a); read(l, b);
                    wr(16#C000# + 2 * i, a); wr(16#C001# + 2 * i, b);
                end loop;
                wr(16#8201#, n / 256); wr(16#8202#, n mod 256); wr(16#8200#, 1); t0 := now;
                got := 0; busy := true; o := null;
                loop
                    wait for 5 us; wait until rising_edge(clk);
                    rd(16#8200#); busy := v(0) = '1'; e := to_integer(unsigned(v(6 downto 4)));
                    rd(16#8203#); avail := 256 * to_integer(unsigned(v)); rd(16#8204#); avail := avail + to_integer(unsigned(v));
                    if got = 0 and o = null then write(o, string'("")); end if;
                    if avail - got >= 1024 or not busy then           -- in parts, as the bridge does it
                        while got < avail loop
                            rd(16#D000# + got mod 2048); hwrite(o, v); got := got + 1;
                        end loop;
                        wr(16#8205#, got / 256); wr(16#8206#, got mod 256);
                    end if;
                    if busy and now - t0 > LIMIT * 1 ms then
                        report "FAIL: list " & integer'image(lists) & " does not end, received " & integer'image(got)
                            & ", lines ATN CLK DATA " & std_logic'image(atn) & std_logic'image(ck) & std_logic'image(dt) severity failure;
                    end if;
                    exit when not busy;
                end loop;
                if e = 0 then write(g, "0 " & o.all & LF); else write(g, "1 " & o.all & LF); end if;
            end if;
        end loop;
        wait for 100 us; save <= '1'; wait for 1 us;
        file_close(g);
        if bad = 0 then report "PASS: all bus times in the limits of VC-8, bytes: " & integer'image(bytes); end if;
        if badsd = 0 then report "PASS: no protocol error on the card, blocks read " & integer'image(nrd) & ", written " & integer'image(nwr); end if;
        report "END: " & integer'image(lists) & " lists, simulated " & time'image(now);
        done <= true; wait;
    end process;
end architecture;
