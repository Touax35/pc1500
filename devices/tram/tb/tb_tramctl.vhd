-- SPDX-License-Identifier: GPL-3.0-or-later
-- Test of TRAMCTL (T-1 and T-11): the same cases and the same expected values as
-- tram5801/tests/gen_t1.py gives for the C model, plus the strobe and handshake outputs.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_tramctl is end entity;

architecture sim of tb_tramctl is
    constant T : time := 770 ns;
    signal phi, reset : std_logic := '0';
    signal sel, rw : std_logic := '0';
    signal rs : std_logic_vector(1 downto 0) := "00";
    signal di, dout : std_logic_vector(7 downto 0) := (others => '0');
    signal doe : std_logic;
    signal opa_rd, opa_wr, opb_rd, opb_wr : std_logic := '0';
    signal ca1, ca2, cb1, cb2 : std_logic := '0';
    signal ca2_o, ca2_oe, cb2_o, cb2_oe, hold, rs0_low : std_logic;
    signal fails, checks : natural := 0;
    signal pulse_seen : natural := 0;
begin
    phi <= not phi after T / 2;
    dut : entity work.TRAMCTL
        generic map (RESET_CYCLES => 20, RS0_CYCLES => 10)
        port map (PHI_OS => phi, RESET => reset, CTL_SEL => sel, RS => rs, RW => rw, DI => di, DO => dout, DOE => doe,
                  OPA_RD => opa_rd, OPA_WR => opa_wr, OPB_RD => opb_rd, OPB_WR => opb_wr,
                  CA1_I => ca1, CA2_I => ca2, CB1_I => cb1, CB2_I => cb2,
                  CA2_O => ca2_o, CA2_OE => ca2_oe, CB2_O => cb2_o, CB2_OE => cb2_oe, HOLD => hold, RS0_LOW => rs0_low);

    -- count the low pulses of CA2 and CB2 when they are outputs
    process (ca2_o, cb2_o) begin
        if falling_edge(ca2_o) or falling_edge(cb2_o) then pulse_seen <= pulse_seen + 1; end if;
    end process;

    process
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
        procedure idle is begin wait for 3 * T; end procedure;
        -- write a TRAMCTL register (r = 0 CRA, 1 CRB, 3 RST)
        procedure wctl(r : natural; v : natural) is
        begin
            sel <= '1'; rw <= '0'; rs <= std_logic_vector(to_unsigned(r, 2)); di <= std_logic_vector(to_unsigned(v, 8));
            wait for 2 * T; sel <= '0'; rw <= '1'; idle;
        end procedure;
        procedure rctl(r : natural; variable v : out natural) is
        begin
            sel <= '1'; rw <= '1'; rs <= std_logic_vector(to_unsigned(r, 2));
            wait for T / 4; v := to_integer(unsigned(dout));
            wait for 2 * T; sel <= '0'; idle;
        end procedure;
        -- access of the data register: port 0 = A, 1 = B. kind 0 = read, 1 = write
        procedure op(pt : natural; kind : natural) is
        begin
            if pt = 0 and kind = 0 then opa_rd <= '1';
            elsif pt = 0 then opa_wr <= '1';
            elsif kind = 0 then opb_rd <= '1';
            else opb_wr <= '1'; end if;
            wait for 2 * T;
            opa_rd <= '0'; opa_wr <= '0'; opb_rd <= '0'; opb_wr <= '0'; idle;
        end procedure;
        procedure drive(line : string; v : std_logic) is
        begin
            if line = "CA1" then ca1 <= v; elsif line = "CA2" then ca2 <= v;
            elsif line = "CB1" then cb1 <= v; else cb2 <= v; end if;
            wait for 3 * T;
        end procedure;
        variable v : natural;

        -- the cases of gen_t1.py for port p (0 = A, 1 = B). L1 and L2 are the names of the lines.
        procedure port_tests(p : natural; l1, l2 : string; tag : string) is
        begin
            wctl(p, 0); op(p, 1); wctl(p, 3);
            drive(l1, '1'); rctl(p, v);
            chk(tag & "L1 rise sets the flag", v = 16#83#);
            op(p, 0); rctl(p, v);
            chk(tag & "a read of OP clears the flag", v = 16#03#);
            drive(l1, '0'); rctl(p, v);
            chk(tag & "L1 fall, positive edge: no flag", v = 16#03#);
            wctl(p, 0); op(p, 1); wctl(p, 1);
            drive(l1, '1'); rctl(p, v);
            chk(tag & "L1 rise, negative edge: no flag", v = 16#01#);
            drive(l1, '0'); rctl(p, v);
            chk(tag & "L1 fall sets the flag", v = 16#81#);
            op(p, 1); rctl(p, v);
            chk(tag & "a write of OP clears the flag", v = 16#01#);
            wctl(p, 0); op(p, 1); wctl(p, 2);
            drive(l1, '1'); rctl(p, v);
            chk(tag & "disabled line: flag hidden", v = 16#02#);
            wctl(p, 3); rctl(p, v);
            chk(tag & "enabled later: the flag shows", v = 16#83#);
            drive(l1, '0'); wctl(p, 0); op(p, 1); wctl(p, 16#18#);
            drive(l2, '1'); rctl(p, v);
            chk(tag & "L2 rise, positive: flag", v = 16#58#);
            wctl(p, 0); op(p, 1); wctl(p, 16#08#);
            drive(l2, '0'); rctl(p, v);
            chk(tag & "L2 fall, negative: flag", v = 16#48#);
            drive(l2, '1'); wctl(p, 0); op(p, 1); wctl(p, 16#10#);
            drive(l2, '0'); drive(l2, '1'); rctl(p, v);
            chk(tag & "L2 flag hidden when show=0", v = 16#10#);
        end procedure;
    begin
        reset <= '1'; wait for 3 * T; reset <= '0'; wait for T;
        chk("HOLD while the reset delay runs", hold = '1');
        rctl(3, v); chk("RST bit 0 is 0 during the delay", v = 0);
        wait for 30 * T;
        chk("HOLD ends", hold = '0');
        rctl(3, v); chk("RST: reset delay over", v = 1);
        rctl(0, v); chk("CRA is 0 after reset", v = 0);
        rctl(1, v); chk("CRB is 0 after reset", v = 0);
        chk("CA2 and CB2 are inputs after reset", ca2_oe = '0' and cb2_oe = '0');

        -- the printer reset pulse
        wctl(3, 1);
        chk("RST write pulls RS0 low", rs0_low = '1');
        wait for 16 * T;
        chk("the RS0 pulse ends", rs0_low = '0');

        port_tests(0, "CA1", "CA2", "A: ");
        port_tests(1, "CB1", "CB2", "B: ");

        -- line 2 as output: LVL shows the output level
        ca1 <= '0'; cb1 <= '0'; ca2 <= '0'; cb2 <= '0'; wait for 3 * T;
        wctl(0, 16#38#); rctl(2, v);
        chk("CRA 38: CA2 output high, LVL bit 1", v = 2 and ca2_oe = '1' and ca2_o = '1');
        wctl(0, 16#30#); rctl(2, v);
        chk("CRA 30: CA2 output low", v = 0 and ca2_o = '0');
        wctl(1, 16#38#); rctl(2, v);
        chk("CRB 38: CB2 output high, LVL bit 3", v = 8 and cb2_oe = '1');
        wctl(1, 16#30#); rctl(2, v);
        chk("CRB 30: CB2 output low", v = 0);
        wctl(0, 0); wctl(1, 0);
        chk("a write of 0 makes line 2 an input again", ca2_oe = '0' and cb2_oe = '0');

        -- pulse (mode 101): CA2 after a read of OPA, CB2 after a write of OPB
        wctl(0, 16#28#); wctl(1, 16#28#);
        chk("pulse mode: CA2 idles high", ca2_o = '1' and cb2_o = '1');
        v := pulse_seen;
        op(0, 0);
        chk("a read of OPA gives one CA2 pulse", pulse_seen = v + 1 and ca2_o = '1');
        op(0, 1);
        chk("a write of OPA gives no CA2 pulse", pulse_seen = v + 1);
        op(1, 1);
        chk("a write of OPB gives one CB2 pulse", pulse_seen = v + 2 and cb2_o = '1');
        op(1, 0);
        chk("a read of OPB gives no CB2 pulse", pulse_seen = v + 2);

        -- handshake (mode 100): low after the access, high on the active edge of line 1
        wctl(0, 16#23#); wctl(1, 16#23#);
        ca1 <= '0'; cb1 <= '0'; wait for 3 * T;
        chk("handshake: idles high", ca2_o = '1' and cb2_o = '1');
        op(0, 0);
        chk("a read of OPA pulls CA2 low", ca2_o = '0');
        drive("CA1", '1');
        chk("CA1 rise lets CA2 go high", ca2_o = '1');
        op(1, 1);
        chk("a write of OPB pulls CB2 low", cb2_o = '0');
        drive("CB1", '1');
        chk("CB1 rise lets CB2 go high", cb2_o = '1');

        -- a reset puts everything back
        wctl(0, 16#3F#); wctl(1, 16#3F#);
        reset <= '1'; wait for 3 * T; reset <= '0'; wait for T;
        rctl(0, v); chk("reset clears CRA", v = 0);
        rctl(1, v); chk("reset clears CRB", v = 0);

        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
