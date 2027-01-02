-- SPDX-License-Identifier: GPL-3.0-or-later
-- R65C21 (components/rtl/R65C21.vhd): registers, ports, all modes of the control lines, the
-- interrupts and the strobes, compared with the data sheet components/doc/R65C21.pdf ("p." is
-- a page of it). Times are counted in half PHI2 cycles from the end of a bus cycle.
-- R65C21_core is tested. R65C21 (the pins) gets the same inputs, with pull-ups, and its pins
-- are compared with the core all the time.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_r65c21 is end entity;

architecture sim of tb_r65c21 is
    constant TC : time := 25 ns;                          -- clk
    constant TH : time := 250 ns;                         -- half a PHI2 cycle (2 MHz)
    subtype byte is std_logic_vector(7 downto 0);
    subtype pair is std_logic_vector(0 to 1);             -- side A, side B

    signal clk, phi2    : std_logic := '0';
    signal res_n        : std_logic := '0';
    signal cs0, cs1     : std_logic := '0';
    signal cs2_n, rw    : std_logic := '1';
    signal rs           : std_logic_vector(1 downto 0) := "00";
    signal di           : byte := x"00";
    signal do           : byte;
    signal doe          : std_logic;
    signal irq          : pair;
    signal pa_x, pb_x   : byte := x"FF";                  -- level from outside on an input pin
    signal pa_f, pb_f   : byte := x"00";                  -- '1' = the load is too strong: the pin is inverted
    signal pa, pb, pao, paoe, pbo, pboe : byte;
    signal c1, c2_x     : pair := "11";                   -- CA1, CB1; CA2, CB2 from outside
    signal c2, c2o, c2oe : pair;
    -- the chip with its pins
    signal w_pa, w_pb, w_d : byte;
    signal w_c2, w_irq  : pair;
    signal compare      : boolean := false;
    signal mismatch     : natural := 0;
    signal done         : boolean := false;
begin
    clk  <= not clk after TC / 2 when not done else '0';
    phi2 <= not phi2 after TH when not done else '0';

    core : entity work.R65C21_core
        port map (clk => clk, RES_n => res_n, PHI2 => phi2, CS0 => cs0, CS1 => cs1, CS2_n => cs2_n, RW => rw, RS => rs,
                  D_I => di, D_O => do, D_OE => doe, IRQA_OE => irq(0), IRQB_OE => irq(1),
                  PA_I => pa, PA_O => pao, PA_OE => paoe, CA1 => c1(0), CA2_I => c2(0), CA2_O => c2o(0), CA2_OE => c2oe(0),
                  PB_I => pb, PB_O => pbo, PB_OE => pboe, CB1 => c1(1), CB2_I => c2(1), CB2_O => c2o(1), CB2_OE => c2oe(1));
    pins : for i in 0 to 7 generate
        pa(i) <= (pao(i) xor pa_f(i)) when paoe(i) = '1' else pa_x(i);
        pb(i) <= (pbo(i) xor pb_f(i)) when pboe(i) = '1' else pb_x(i);
    end generate;
    lines : for s in 0 to 1 generate
        c2(s) <= c2o(s) when c2oe(s) = '1' else c2_x(s);
    end generate;

    -- the chip with its pins: an input is pulled up, or pulled low from outside
    chip : entity work.R65C21
        port map (clk => clk, PA => w_pa, PB => w_pb, CB1 => c1(1), CB2 => w_c2(1), RW => rw, CS0 => cs0,
                  CS2_n => cs2_n, CS1 => cs1, PHI2 => phi2, D => w_d, RES_n => res_n, RS => rs,
                  IRQB_n => w_irq(1), IRQA_n => w_irq(0), CA2 => w_c2(0), CA1 => c1(0));
    wpins : for i in 0 to 7 generate
        w_pa(i) <= '0' when paoe(i) = '0' and pa_x(i) = '0' else 'H';
        w_pb(i) <= '0' when pboe(i) = '0' and pb_x(i) = '0' else 'H';
    end generate;
    wlines : for s in 0 to 1 generate
        w_c2(s) <= '0' when c2oe(s) = '0' and c2_x(s) = '0' else 'H';
    end generate;
    w_irq <= "HH";
    w_d   <= di when rw = '0' else (others => 'Z');
    process (clk)
    begin
        if falling_edge(clk) and compare and pa_f = x"00" and pb_f = x"00" then
            if to_x01(w_pa) /= pa or to_x01(w_pb) /= pb or to_x01(w_c2) /= c2 or to_x01(w_irq) /= not irq
               or (doe = '1' and w_d /= do) or (rw = '1' and doe = '0' and w_d /= "ZZZZZZZZ") then
                mismatch <= mismatch + 1;
            end if;
        end if;
    end process;

    process
        variable fails, f0, m, e : integer := 0;
        variable q, want, v      : byte;
        variable t0              : time;
        variable ok              : boolean;
        variable p1, p2          : std_logic;

        procedure check(ok : boolean; what : string) is
        begin
            if ok then report "PASS: " & what;
            else fails := fails + 1; report "FAIL: " & what; end if;
        end procedure;
        -- one bus cycle. It starts and ends just after PHI2 falls. t0 = the time of its end.
        procedure wr(r : natural; v : byte) is
        begin
            rs <= std_logic_vector(to_unsigned(r, 2)); rw <= '0'; cs0 <= '1'; cs1 <= '1'; cs2_n <= '0'; di <= v;
            wait until falling_edge(phi2);
            t0 := now;
            wait for 1 ns;
            cs0 <= '0'; cs1 <= '0'; cs2_n <= '1'; rw <= '1'; di <= x"5A";
        end procedure;
        procedure rd(r : natural) is
        begin
            rs <= std_logic_vector(to_unsigned(r, 2)); rw <= '1'; cs0 <= '1'; cs1 <= '1'; cs2_n <= '0';
            wait until falling_edge(phi2);
            q := do;
            t0 := now;
            wait for 1 ns;
            cs0 <= '0'; cs1 <= '0'; cs2_n <= '1';
        end procedure;
        procedure cyc(k : natural) is
        begin
            for i in 1 to k loop wait until falling_edge(phi2); end loop;
            wait for 1 ns;
        end procedure;
        -- a check that only reports a failure
        procedure quiet(r : natural; v : byte; what : string) is
        begin
            rd(r);
            if q /= v then check(false, what & ": register " & integer'image(r) & " is " & to_hstring(q) & ", not " & to_hstring(v)); end if;
        end procedure;
        impure function half return integer is              -- half PHI2 cycles since t0
        begin
            return (now - t0) / TH;
        end function;
        procedure until_c2(s : natural; v : std_logic) is
        begin
            if c2(s) /= v then wait until c2(s) = v for 20 * TH; end if;
        end procedure;
        procedure reset is
        begin
            res_n <= '0'; cyc(2); res_n <= '1'; cyc(1);
        end procedure;
        function side(s : natural) return string is
        begin
            if s = 0 then return "A"; else return "B"; end if;
        end function;
        function if1(c : boolean; v : byte) return byte is
        begin
            if c then return v; else return x"00"; end if;
        end function;
        function num(n : natural) return byte is
        begin
            return std_logic_vector(to_unsigned(n, 8));
        end function;
    begin
        -------------------------------------------------------------- reset and registers (p. 1-20, 1-21)
        cyc(4); res_n <= '1'; cyc(1);
        compare <= true;
        f0 := fails;
        for r in 0 to 3 loop quiet(r, x"00", "after reset"); end loop;
        check(fails = f0 and paoe = x"00" and pboe = x"00" and c2oe = "00" and irq = "00",
              "reset: all registers are 0, all lines are inputs, no interrupt");
        for s in 0 to 1 loop
            f0 := fails;
            for i in 0 to 255 loop
                wr(2 * s + 1, x"00"); wr(2 * s, num(i));                      -- direction
                wr(2 * s + 1, x"04"); wr(2 * s, num(255 - i));                -- output
                if (s = 0 and (pao /= num(255 - i) or paoe /= num(i))) or (s = 1 and (pbo /= num(255 - i) or pboe /= num(i))) then
                    cyc(1);
                end if;
                if (s = 0 and (pao /= num(255 - i) or paoe /= num(i))) or (s = 1 and (pbo /= num(255 - i) or pboe /= num(i))) then
                    check(false, "output and direction " & to_hstring(num(i)));
                end if;
                wr(2 * s + 1, x"00"); quiet(2 * s, num(i), "direction register");
            end loop;
            check(fails = f0, "side " & side(s) & ": bit 2 of the control register chooses data or direction, all values");
            f0 := fails;
            for i in 0 to 255 loop
                wr(2 * s + 1, num(i)); quiet(2 * s + 1, num(i) and x"3F", "control register");
                quiet(3 - 2 * s, x"00", "the other control register");
            end loop;
            wr(2 * s + 1, x"00");
            check(fails = f0, "CR" & side(s) & ": bits 5 to 0 are read as written, bits 7 and 6 cannot be written");
        end loop;

        -------------------------------------------------------------- bus (p. 1-20, 1-26)
        reset;
        wr(0, x"5A");
        f0 := fails;
        for i in 0 to 7 loop
            v := num(i);
            cs0 <= v(0); cs1 <= v(1); cs2_n <= v(2); rs <= "00"; rw <= '0'; di <= x"C3"; cyc(1);
            cs0 <= '0'; cs1 <= '0'; cs2_n <= '1'; rw <= '1';
            if i = 3 then quiet(0, x"C3", "write"); wr(0, x"5A"); else quiet(0, x"5A", "no write"); end if;
        end loop;
        check(fails = f0, "a write needs CS0 = 1, CS1 = 1 and CS2 = 0");
        ok := true;
        for i in 0 to 15 loop
            v := num(i);
            cs0 <= v(0); cs1 <= v(1); cs2_n <= v(2); rw <= v(3); rs <= "01"; di <= x"00";
            wait for 100 ns; ok := ok and doe = '0';
            wait until rising_edge(phi2); wait for 100 ns;
            ok := ok and (doe = '1') = (i = 11);
            wait until falling_edge(phi2); wait for 1 ns;
            ok := ok and doe = '0';
        end loop;
        cs0 <= '0'; cs1 <= '0'; cs2_n <= '1'; rw <= '1';
        check(ok, "the chip drives the bus only in a selected read while PHI2 is high");

        -------------------------------------------------------------- ports (p. 1-23, 1-26)
        reset;
        wr(0, x"F0"); wr(2, x"0F"); wr(1, x"04"); wr(3, x"04"); wr(0, x"C5"); wr(2, x"3A");
        pa_x <= x"06"; pb_x <= x"90"; cyc(1);
        check(pa = x"C6" and pb = x"9A", "directions: a 1 is an output, a 0 is an input");
        rd(0); ok := q = x"C6"; rd(2);
        check(ok and q = x"9A", "a read gives the inputs and the outputs together");
        pa_f <= x"80"; pb_f <= x"02"; cyc(1);
        rd(0); ok := q = x"46"; rd(2);
        check(ok and q = x"9A", "an overloaded output: port A gives the level of the pin, port B the register");
        pa_f <= x"00"; pb_f <= x"00";
        pa_x <= x"FF"; pb_x <= x"FF";

        -------------------------------------------------------------- flags and interrupts (p. 1-21, 1-24, 1-25)
        for s in 0 to 1 loop
            reset;
            f0 := fails;
            -- all control registers with line 2 as an input (bit 5 = 0), each edge of each line
            for i in 0 to 31 loop
                v := num(i);
                p1 := v(1); p2 := v(4);
                c1 <= "11"; c2_x <= "11"; cyc(1);
                wr(2 * s + 1, x"04"); rd(2 * s);                               -- clears both flags
                wr(2 * s + 1, v); cyc(1);
                quiet(2 * s + 1, v, "no edge yet");
                c1(s) <= '0'; cyc(1);
                quiet(2 * s + 1, v or if1(p1 = '0', x"80"), "line 1 falls");
                if (irq(s) = '1') /= (p1 = '0' and v(0) = '1') then check(false, "IRQ, line 1 falls, control " & to_hstring(v)); end if;
                c1(s) <= '1'; cyc(1);
                quiet(2 * s + 1, v or x"80", "line 1 rises");
                c2_x(s) <= '0'; cyc(1);
                quiet(2 * s + 1, v or x"80" or if1(p2 = '0', x"40"), "line 2 falls");
                c2_x(s) <= '1'; cyc(1);
                quiet(2 * s + 1, v or x"C0", "line 2 rises");
                if irq(s) /= (v(0) or v(3)) or irq(1 - s) /= '0' then check(false, "IRQ, both flags, control " & to_hstring(v)); end if;
                -- what clears the flags
                wr(2 * s, x"00"); quiet(2 * s + 1, v or x"C0", "a write of the data or direction register keeps the flags");
                rd(2 - 2 * s); quiet(2 * s + 1, v or x"C0", "an access to the other side keeps the flags");
                wr(2 * s + 1, v and x"3B"); rd(2 * s); quiet(2 * s + 1, (v and x"3B") or x"C0", "a read of the direction register keeps the flags");
                wr(2 * s + 1, v or x"04"); rd(2 * s); quiet(2 * s + 1, v or x"04", "a read of the data register clears both flags");
                if irq /= "00" then check(false, "IRQ after the read"); end if;
                -- line 2 alone
                c2_x(s) <= not p2; cyc(1); wr(2 * s + 1, v or x"04"); rd(2 * s);
                c2_x(s) <= p2; cyc(1);
                quiet(2 * s + 1, v or x"44", "line 2 alone");
                if irq(s) /= v(3) then check(false, "IRQ, line 2, control " & to_hstring(v)); end if;
                rd(2 * s);
            end loop;
            check(fails = f0, "side " & side(s) & ": flags 7 and 6 for both edges, IRQ with bits 0 and 3, only a read of the data clears them (32 settings)");
            -- a flag that is set before it is enabled
            wr(2 * s + 1, x"04"); c1 <= "11"; cyc(1); rd(2 * s); c1(s) <= '0'; cyc(1); ok := irq(s) = '0';
            wr(2 * s + 1, x"05"); cyc(1); ok := ok and irq(s) = '1'; wr(2 * s + 1, x"04"); cyc(1); ok := ok and irq(s) = '0';
            check(ok, "side " & side(s) & ": the enable bit works on a flag that is already set");
            -- a short pulse, and an edge in the read cycle that clears the flag
            rd(2 * s); wait for 60 ns; c1(s) <= '1'; wait for 60 ns; c1(s) <= '0'; cyc(1);
            rd(2 * s + 1); ok := q = x"84"; rd(2 * s); c1(s) <= '1'; cyc(1);
            rs <= std_logic_vector(to_unsigned(2 * s, 2)); cs0 <= '1'; cs1 <= '1'; cs2_n <= '0';
            wait until falling_edge(phi2); c1(s) <= '0'; wait for 1 ns; cs0 <= '0'; cs1 <= '0'; cs2_n <= '1'; cyc(1);
            rd(2 * s + 1);
            check(ok and q = x"84", "side " & side(s) & ": a pulse shorter than a cycle counts, and an edge at the end of a read is not lost");
            -- line 2 as an output: bit 6 is 0
            rd(2 * s); wr(2 * s + 1, x"04"); c2_x(s) <= '1'; cyc(1); c2_x(s) <= '0'; cyc(1);
            rd(2 * s + 1); ok := q = x"44";
            wr(2 * s + 1, x"3C"); cyc(1); rd(2 * s + 1); ok := ok and q = x"3C" and irq(s) = '0';
            wr(2 * s + 1, x"34"); cyc(1); wr(2 * s + 1, x"3C"); cyc(1); rd(2 * s + 1);
            check(ok and q = x"3C" and irq(s) = '0', "side " & side(s) & ": bit 6 is always 0 when line 2 is an output");
        end loop;

        -------------------------------------------------------------- line 2 as an output (p. 1-24 to 1-27)
        reset;
        for s in 0 to 1 loop
            ok := c2oe(s) = '0';
            wr(2 * s + 1, x"34"); cyc(1); ok := ok and c2oe(s) = '1' and c2(s) = '0';
            wr(2 * s + 1, x"3C"); cyc(1); ok := ok and c2(s) = '1';
            rd(2 * s); wr(2 * s, x"00"); cyc(3); ok := ok and c2(s) = '1';
            wr(2 * s + 1, x"34"); rd(2 * s); wr(2 * s, x"00"); cyc(3); ok := ok and c2(s) = '0';
            check(ok, "C" & side(s) & "2, modes 110 and 111: a fixed level");
            -- handshake, for both edges of line 1
            for i in 0 to 1 loop
                v := x"24" or num(2 * i);
                p1 := v(1);
                c1(s) <= not p1; cyc(1);
                wr(2 * s + 1, v); cyc(2); ok := c2(s) = '1';
                wr(2 * s + 1, v and x"3B"); rd(2 * s); wr(2 * s, x"FF"); cyc(2); ok := ok and c2(s) = '1';
                wr(2 * s + 1, v);
                if s = 0 then wr(0, x"11"); else rd(2); end if;
                cyc(3); ok := ok and c2(s) = '1';
                check(ok, "C" & side(s) & "2: no strobe from the direction register, and for A only from a read, for B only from a write");
                if s = 0 then rd(0); else wr(2, x"22"); end if;
                until_c2(s, '0'); m := half;
                cyc(5); ok := m = s and c2(s) = '0';
                c1(s) <= p1; wait for 100 ns; ok := ok and c2(s) = '1';
                cyc(1); rd(2 * s + 1); ok := ok and q = (v or x"80");
                c1(s) <= not p1; cyc(2); ok := ok and c2(s) = '1';
                -- the line that is not the active edge does nothing
                if s = 0 then rd(0); else wr(2, x"22"); end if;
                cyc(2); c1(s) <= p1; cyc(1);
                if s = 0 then rd(0); else wr(2, x"22"); end if;
                cyc(2); c1(s) <= not p1; cyc(2); ok := ok and c2(s) = '0';
                check(ok, "C" & side(s) & "2, mode 100, edge " & integer'image(i) & ": low after " & integer'image(s)
                      & " half cycles, high again on the active edge of C" & side(s) & "1");
            end loop;
            -- pulse. C?2 is still low from the handshake: the next edge of PHI2 ends that
            ok := c2(s) = '0'; wr(2 * s + 1, x"2C"); cyc(2); ok := ok and c2(s) = '1';
            if s = 0 then rd(0); else wr(2, x"33"); end if;
            until_c2(s, '0'); m := half; until_c2(s, '1'); e := half;
            check(ok and m = s and e = s + 2, "C" & side(s) & "2, mode 101: low for one cycle from half cycle " & integer'image(m));
            cyc(2);
            if s = 0 then rd(0); rd(0); else wr(2, x"33"); wr(2, x"44"); end if;
            until_c2(s, '0'); cyc(3);
            check(c2(s) = '1', "C" & side(s) & "2, mode 101: two accesses in a row end high");
            -- leaving the mode in the middle
            wr(2 * s + 1, x"24"); if s = 0 then rd(0); else wr(2, x"33"); end if;
            cyc(2); ok := c2(s) = '0'; wr(2 * s + 1, x"3C"); cyc(1); ok := ok and c2(s) = '1';
            wr(2 * s + 1, x"24"); cyc(1);
            check(ok and c2(s) = '1', "C" & side(s) & "2: a new mode ends a strobe");
        end loop;

        -------------------------------------------------------------- reset while in use
        wr(1, x"00"); wr(0, x"FF"); wr(1, x"07"); wr(3, x"00"); wr(2, x"FF"); wr(3, x"24"); wr(0, x"77"); wr(2, x"88"); cyc(1);
        c1 <= "11"; cyc(1); c1 <= "00"; cyc(1); c1 <= "11"; cyc(1); ok := irq(0) = '1' and c2(1) = '1';
        res_n <= '0'; cyc(1); ok := ok and irq = "00" and paoe = x"00" and pboe = x"00" and c2oe = "00"; res_n <= '1'; cyc(1);
        for r in 0 to 3 loop rd(r); ok := ok and q = x"00"; end loop;
        wr(1, x"04"); wr(3, x"04"); cyc(1);
        check(ok and pao = x"00" and pbo = x"00", "a reset clears all registers and flags");

        check(mismatch = 0, "the chip with its pins does the same as the core (" & integer'image(mismatch) & " differences)");
        if fails = 0 then report "ALL CHECKS PASSED"; else report "CHECKS FAILED: " & integer'image(fails); end if;
        done <= true;
        wait;
    end process;
end architecture;
