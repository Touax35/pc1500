-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Testbench : tb_ce158_rtl
-- File      : devices/ce158/tb/tb_ce158_rtl.vhd
-- Purpose   : Checks the CE-158 RTL (devices/ce158/rtl, library ce158) against the
--             simulation model (devices/ce158/sim, library work). Both boards get the
--             same bus cycles, the same RS-232 input and the same printer.
--             Every read compares the two data buses; the serial output of both
--             is decoded and compared; the other outputs are compared at each
--             step. The steps are the digital groups of tb_ce158 (T1-T8, T11).
-- Run       : tools/ce158_rtl.sh
-- Output    : one "PASS:" or "FAIL:" line per check, then "ALL CHECKS PASSED" or
--             "CHECKS FAILED: n".
--
-- The simulation model is powered from its adapter input and VCC; its power-on
-- reset (MON_RESET) is the RESET of the RTL board, so both start together. The
-- two baud rate oscillators are not in phase, so a serial frame from the two
-- boards can start up to one UART clock apart: the decoders compare characters,
-- not edges.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

library ce158;

entity tb_ce158_rtl is
    generic (CLK_HZ : positive := 100_000_000);      -- RTL clk; 27_000_000 is the Tang Nano 20K
end entity tb_ce158_rtl;

architecture tb of tb_ce158_rtl is

    constant T_POS : time := 770 ns;         -- pOS, 1.3 MHz
    constant TCO   : time := 60 ns;          -- CPU output delay after a pOS edge
    constant T_CLK : time := 1 sec / CLK_HZ;

    signal clk      : std_logic := '0';
    signal vcc      : real := 0.0;
    signal phi      : std_logic := '0';
    signal ad       : std_logic_vector(15 downto 0) := (others => '0');
    signal d        : std_logic_vector(7 downto 0) := (others => 'Z');  -- sim board bus
    signal wdata    : std_logic_vector(7 downto 0) := (others => '0');  -- RTL DI
    signal me1, me0 : std_logic := '0';
    signal rw       : std_logic := '1';
    signal dme0     : std_logic := '0';
    signal pv, pu   : std_logic := '0';
    signal int_net  : std_logic;

    -- simulation model
    signal td_v, rts_v, dtr_v : real;
    signal rd_v               : real := -10.0;
    signal cts_v, dsr_v, dcd_v : real := 0.0;
    signal data_s             : std_logic_vector(8 downto 1);
    signal strobe_s, init_s   : std_logic;
    signal busy               : std_logic := '0';
    signal soc_force          : real := -1.0;
    signal vc_pos, vc_neg, vdd, vbat, i_chg : real;
    signal por_reset, div_s   : std_logic;

    -- RTL
    signal r_do               : std_logic_vector(7 downto 0);
    signal r_doe, r_int       : std_logic;
    signal r_txd, r_rts, r_dtr : std_logic;
    signal r_rxd              : std_logic := '1';
    signal r_cts, r_dsr, r_dcd : std_logic := '0';
    signal r_data             : std_logic_vector(8 downto 1);
    signal r_strobe, r_init   : std_logic;
    signal r_busy             : std_logic;
    signal r_lowbat           : std_logic := '0';
    signal r_div              : std_logic;
    signal r_cr               : std_logic_vector(7 downto 0);

    -- serial decoders: the framing they expect
    signal mon_tb    : time := 833333 ns;    -- bit time
    signal mon_bits  : natural := 8;
    signal mon_par   : boolean := false;
    signal td_l      : std_logic;            -- sim TD as a logic level
    type dec_t is record
        n    : natural;                      -- characters decoded
        byte : std_logic_vector(7 downto 0);
        par  : std_logic;
        stop : boolean;
    end record;
    type dec_arr_t is array (0 to 1) of dec_t;
    signal dec : dec_arr_t := (others => (0, x"00", '0', false));   -- 0 = model, 1 = RTL
    alias dec_s : dec_t is dec(0);
    alias dec_r : dec_t is dec(1);

    -- T11: an RTL HD14569B on its own clock enable
    signal u_en       : std_logic := '0';
    signal u_a, u_b   : std_logic_vector(3 downto 0) := x"0";
    signal u_ctla     : std_logic := '0';
    signal u_cf       : std_logic := '1';
    signal u_pe, u_q  : std_logic;
    signal u_ratio, u_qhigh : natural := 0;
    signal u_pes      : natural := 0;        -- PE OUT pulses seen

    signal running   : boolean := true;

begin

    clk <= not clk after T_CLK / 2 when running else clk;
    phi <= not phi after T_POS / 2 when running else phi;
    int_net <= 'L';                               -- PC-1500: 100 ohm to GND on INT

    sim : entity work.CE158
        port map (VCC => vcc, PHI_OS => phi, AD => ad, D => d, ME1 => me1, RW => rw,
                  DME0 => dme0, PV => pv, PU => pu, INT => int_net,
                  TD_V => td_v, RD_V => rd_v, RTS_V => rts_v, CTS_V => cts_v,
                  DSR_V => dsr_v, DCD_V => dcd_v, DTR_V => dtr_v,
                  DATA => data_s, STROBE_n => strobe_s, BUSY => busy, INIT_n => init_s,
                  V_ADAPTER => 0.0, POWER_SW => '1', BATT_SOC_FORCE => soc_force,
                  MON_VC_POS => vc_pos, MON_VC_NEG => vc_neg, MON_VDD => vdd, MON_VBAT => vbat,
                  MON_I_CHG => i_chg, MON_RESET => por_reset, MON_UARTCLK => div_s);

    -- The RTL sees the same lines: RS-232 voltages as logic, BUSY open = busy.
    r_rxd  <= '1' when rd_v < 0.0 else '0';
    r_cts  <= '1' when cts_v > 3.0 else '0';
    r_dsr  <= '1' when dsr_v > 3.0 else '0';
    r_dcd  <= '1' when dcd_v > 3.0 else '0';
    r_busy <= '0' when busy = '0' else '1';

    rtl : entity ce158.CE158
        generic map (CLK_HZ => CLK_HZ)
        port map (clk => clk, RESET => por_reset, PHI_OS => phi, AD => ad, DI => wdata,
                  DO => r_do, DOE => r_doe, ME1 => me1, RW => rw, DME0 => dme0,
                  PV => pv, PU => pu, INT_I => r_int, INT_O => r_int,
                  TXD => r_txd, RXD => r_rxd, RTS_O => r_rts, CTS_I => r_cts,
                  DSR_I => r_dsr, DCD_I => r_dcd, DTR_O => r_dtr,
                  DATA => r_data, STROBE_n => r_strobe, BUSY => r_busy, INIT_n => r_init,
                  LOWBAT => r_lowbat, MON_UARTCLK => r_div, MON_UART_CR => r_cr);

    td_l <= '1' when td_v < -3.0 else '0' when td_v > 3.0 else 'X';

    -- One decoder per board. A frame starts at a falling edge; each bit is taken
    -- in its middle.
    decode : for k in 0 to 1 generate
        signal line : std_logic;
    begin
        line <= td_l when k = 0 else r_txd;
        process
            variable c : dec_t := (0, x"00", '0', false);
        begin
            wait until line = '0';
            wait for mon_tb / 2;
            if line = '0' then
                c.byte := x"00";
                for i in 0 to mon_bits - 1 loop
                    wait for mon_tb;
                    c.byte(i) := line;
                end loop;
                if mon_par then
                    wait for mon_tb;
                    c.par := line;
                end if;
                wait for mon_tb;
                c.stop := line = '1';
                c.n := c.n + 1;
                dec(k) <= c;
            end if;
            if line /= '1' then wait until line = '1'; end if;
        end process;
    end generate;

    -- T11 divider
    u_tick : process (clk)
        variable n : natural := 0;
    begin
        if rising_edge(clk) then
            n := n + 1;
            if n = CLK_HZ / 500_000 then n := 0; u_en <= '1'; else u_en <= '0'; end if;   -- 500 kHz
        end if;
    end process;
    u_div : entity ce158.HD14569B
        port map (clk => clk, CLK_EN => u_en, DP_A => u_a, DP_B => u_b, CTL_A => u_ctla,
                  CTL_B => '0', CF => u_cf, PE_OUT => u_pe, Q => u_q);
    u_meas : process (clk)
        variable n, qh : natural := 0;
        variable pe_d  : std_logic := '0';
    begin
        if rising_edge(clk) and u_en = '1' then
            n := n + 1;
            if u_q = '1' then qh := qh + 1; end if;
            if u_pe = '1' then
                u_ratio <= n;  u_qhigh <= qh;  n := 0;  qh := 0;
                u_pes <= u_pes + 1;
            end if;
        end if;
    end process;

    test : process
        variable fails, checks : natural := 0;
        variable rs, rr : std_logic_vector(7 downto 0);
        variable t0, t1, ts, tr : time;
        variable ok    : boolean;
        variable n0    : natural;

        procedure check (cond : boolean; msg : string) is
        begin
            checks := checks + 1;
            if cond then
                report "PASS: " & msg severity note;
            else
                fails := fails + 1;
                report "FAIL: " & msg severity error;
            end if;
        end procedure;

        function hex (v : std_logic_vector) return string is
        begin
            return to_hstring(To_X01(v));
        end function;

        -- One bus cycle on both boards. rs = sim D, rr = RTL D ('Z' when DOE = 0).
        procedure cycle (addr : in std_logic_vector(15 downto 0); wr : in boolean;
                         v : in std_logic_vector(7 downto 0); in_me0 : in boolean;
                         q_s, q_r : out std_logic_vector(7 downto 0)) is
        begin
            wait until falling_edge(phi);
            wait for TCO;
            ad <= addr;  rw <= '1';
            if in_me0 then me0 <= '1'; dme0 <= '1'; else me1 <= '1'; end if;
            wait until rising_edge(phi);
            wait for TCO;
            if wr then rw <= '0'; d <= v; wdata <= v; end if;
            wait until rising_edge(phi);
            q_s := d;
            if r_doe = '1' then q_r := r_do; else q_r := (others => 'Z'); end if;
            wait for TCO;
            me0 <= '0';  dme0 <= '0';  me1 <= '0';  rw <= '1';  d <= (others => 'Z');
        end procedure;

        procedure wr1 (addr : std_logic_vector(15 downto 0); v : std_logic_vector(7 downto 0)) is
            variable a, b : std_logic_vector(7 downto 0);
        begin
            cycle(addr, true, v, false, a, b);
        end procedure;

        -- Read in ME1 or ME0 and check that both boards give the same byte
        -- (bits in mask only). The byte of the model is returned.
        procedure rd (addr : std_logic_vector(15 downto 0); use_me0 : boolean;
                      v : out std_logic_vector(7 downto 0);
                      mask : std_logic_vector(7 downto 0) := x"FF") is
            variable a, b : std_logic_vector(7 downto 0);
            variable same : boolean := true;
        begin
            cycle(addr, false, x"00", use_me0, a, b);
            for i in 0 to 7 loop
                if mask(i) = '1' and To_X01Z(a(i)) /= To_X01Z(b(i)) then same := false; end if;
            end loop;
            check(same, "  read " & hex(addr) & ": model " & to_string(a) & ", RTL " & to_string(b));
            v := a;
        end procedure;

        procedure rd1 (addr : std_logic_vector(15 downto 0); v : out std_logic_vector(7 downto 0)) is
        begin
            rd(addr, false, v);
        end procedure;

        procedure rd0 (addr : std_logic_vector(15 downto 0); v : out std_logic_vector(7 downto 0)) is
        begin
            rd(addr, true, v);
        end procedure;

        function bit_time (baud : real) return time is
        begin
            return integer(1.0e9 / baud) * 1 ns;
        end function;

        -- Send one character to both boards (8 bits, no parity).
        procedure rs232_put (baud : real; byte : std_logic_vector(7 downto 0); good_stop : boolean) is
            constant TB : time := bit_time(baud);
        begin
            rd_v <= 10.0;  wait for TB;
            for i in 0 to 7 loop
                if byte(i) = '1' then rd_v <= -10.0; else rd_v <= 10.0; end if;
                wait for TB;
            end loop;
            if good_stop then rd_v <= -10.0; else rd_v <= 10.0; end if;
            wait for TB;
            rd_v <= -10.0;
        end procedure;

        -- Wait for the next character of both boards and compare them.
        procedure both_frames (expect : std_logic_vector(7 downto 0); par : std_logic; msg : string) is
            constant n_s : natural := dec_s.n;
            constant n_r : natural := dec_r.n;
        begin
            wait until dec_s.n > n_s and dec_r.n > n_r for 30 ms;
            check(dec_s.n > n_s and dec_r.n > n_r and dec_r.byte = expect and dec_s.byte = expect
                  and dec_r.stop and dec_s.stop and (not mon_par or (dec_r.par = par and dec_s.par = par)),
                  msg & ": model " & hex(dec_s.byte) & ", RTL " & hex(dec_r.byte) & " (expect " & hex(expect) & ")");
        end procedure;

        procedure period (signal c : std_logic; p : out time) is
            variable a : time;
        begin
            wait until rising_edge(c) for 5 ms;
            wait until rising_edge(c) for 5 ms;
            a := now;
            wait until rising_edge(c) for 5 ms;
            p := now - a;
        end procedure;

        function near (a, b, tol : time) return boolean is
        begin
            return a >= b - tol and a <= b + tol;
        end function;

        -- outputs that do not depend on the oscillator phase
        procedure same_outputs (msg : string) is
        begin
            check(((dtr_v > 0.0) = (r_dtr = '1')) and ((rts_v > 0.0) = (r_rts = '1'))
                  and To_X01(data_s) = r_data and To_X01(init_s) = r_init
                  and (To_X01(int_net) = r_int),
                  msg & ": DTR " & std_logic'image(r_dtr) & ", RTS " & std_logic'image(r_rts)
                  & ", DATA " & hex(r_data) & ", INIT " & std_logic'image(r_init)
                  & ", INT " & std_logic'image(r_int) & " equal on both boards");
        end procedure;

    begin
        d <= (others => 'Z');
        ------------------------------------------------------------------ T0 power-up
        report "INFO: T0 power-up (the model's power-on reset is the RTL RESET)";
        for i in 1 to 20 loop
            vcc <= 0.25 * real(i);
            wait for 50 us;
        end loop;
        wait until por_reset = '0' for 30 ms;
        wait for 30 ms - now;
        check(r_txd = '1' and td_l = '1', "T0 TD idles at mark on both boards");
        same_outputs("T0 after reset");

        ------------------------------------------------------------------ T1 ROM
        report "INFO: T1 ROM";
        pv <= '1';  pu <= '0';
        ok := true;
        for i in 0 to 4 loop
            rd0(std_logic_vector(to_unsigned(16#8000# + i, 16)), rs);
        end loop;
        rd0(x"82EC", rs);  check(rs = x"FD", "T1 low bank 82EC = FD");
        pu <= '1';
        rd0(x"82EC", rs);  check(rs = x"EB", "T1 high bank 82EC = EB");
        pu <= '0';  pv <= '0';
        rd0(x"8000", rs);  check(rs = "ZZZZZZZZ", "T1 ROM off the bus when PV = 0");
        pv <= '1';
        rd0(x"A000", rs);
        rd1(x"8000", rs);

        ------------------------------------------------------------------ T2 LH5811
        report "INFO: T2 LH5811 set-up";
        wr1(x"D00C", x"C3");
        wr1(x"D00D", x"7F");
        wr1(x"D00E", x"03");
        wr1(x"D00F", x"FF");
        wr1(x"D008", x"A1");
        rd1(x"D00C", rs);  check(rs = x"C3", "T2 DDA = C3");
        rd1(x"D008", rs);  check(rs = x"A1", "T2 PC = A1");

        ------------------------------------------------------------------ T3 DTR/RTS
        report "INFO: T3 DTR and RTS";
        wait for 20 us;
        same_outputs("T3 PA = 03");
        wr1(x"D00E", x"00");  wait for 20 us;
        same_outputs("T3 PA = 00");
        check(r_dtr = '1' and r_rts = '1', "T3 PA0 = PA1 = 0: DTR and RTS on");
        wr1(x"D00E", x"02");  wait for 20 us;
        same_outputs("T3 PA = 02");
        wr1(x"D00E", x"00");

        ------------------------------------------------------------------ T4 handshake inputs
        report "INFO: T4 CTS, CD, DSR";
        rd1(x"D00E", rs);
        check(To_X01(rs(4 downto 2)) = "111", "T4 open lines read 1");
        cts_v <= 10.0;  dsr_v <= 10.0;  dcd_v <= 10.0;  wait for 20 us;
        rd1(x"D00E", rs);
        check(To_X01(rs(4 downto 2)) = "000", "T4 lines on read 0");
        cts_v <= -10.0;  wait for 20 us;
        rd1(x"D00E", rs);
        cts_v <= 10.0;

        ------------------------------------------------------------------ T5 baud rates
        report "INFO: T5 baud rate divider";
        period(div_s, ts);  period(r_div, tr);
        check(near(ts, 52083 ns, 200 ns) and near(tr, 52083 ns, 200 ns),
              "T5 1200 bd: model " & time'image(ts) & ", RTL " & time'image(tr));
        wr1(x"D00E", x"80");  wr1(x"D008", x"A0");
        period(div_s, ts);  period(r_div, tr);
        check(near(ts, 26042 ns, 200 ns) and near(tr, 26042 ns, 200 ns),
              "T5 2400 bd: model " & time'image(ts) & ", RTL " & time'image(tr));
        wr1(x"D00E", x"00");  wr1(x"D008", x"AB");
        period(div_s, ts);  period(r_div, tr);
        check(near(ts, 572917 ns, 500 ns) and near(tr, 572917 ns, 500 ns),
              "T5 110 bd: model " & time'image(ts) & ", RTL " & time'image(tr));
        wr1(x"D008", x"A1");
        wait for 2 ms;
        period(div_s, ts);  period(r_div, tr);
        check(near(ts, 52083 ns, 200 ns) and near(tr, 52083 ns, 200 ns),
              "T5 back to 1200 bd: model " & time'image(ts) & ", RTL " & time'image(tr));

        ------------------------------------------------------------------ T6 UART transmit
        report "INFO: T6 UART transmit";
        mon_tb <= bit_time(1200.0);  mon_bits <= 8;  mon_par <= false;
        wr1(x"D201", x"19");
        rd1(x"D203", rs);  check(rs = x"C0", "T6 status C0");
        check(r_cr = x"19", "T6 RTL control register monitor = " & hex(r_cr));
        wr1(x"D200", x"55");
        rd1(x"D203", rs);
        both_frames(x"55", '0', "T6 8N1 55");
        wait for 2 ms;
        rd1(x"D203", rs);  check(rs = x"C0", "T6 status C0 after the frame");
        mon_bits <= 7;  mon_par <= true;
        wr1(x"D201", x"12");
        wr1(x"D200", x"41");
        both_frames(x"41", '0', "T6 7E1 41");
        wr1(x"D200", x"43");
        both_frames(x"43", '1', "T6 7E1 43");
        wait for 2 ms;
        mon_bits <= 8;  mon_par <= false;

        ------------------------------------------------------------------ T7 UART receive, interrupt
        report "INFO: T7 UART receive and interrupt";
        wr1(x"D201", x"19");
        wr1(x"D00A", x"01");
        rd1(x"D202", rs);
        wr1(x"D00B", x"00");
        wait for 5 us;
        same_outputs("T7 before reception");
        rd(x"DE00", false, rs, x"80");
        rs232_put(1200.0, x"A5", true);
        wait for 1 ms;
        same_outputs("T7 after a character");
        check(r_int = '1', "T7 RTL INT_O = 1 after a character");
        rd(x"DE00", false, rs, x"80");
        check(To_X01(rs(7)) = '0', "T7 DE00 bit 7 = 0");
        rd1(x"D203", rs);
        rd1(x"D202", rs);  check(rs = x"A5", "T7 RHR = A5");
        rd1(x"D203", rs);
        wr1(x"D00B", x"00");
        wait for 5 us;
        same_outputs("T7 after IF is cleared");
        rs232_put(1200.0, x"3C", false);
        wait for 1 ms;
        rd1(x"D203", rs);  check(To_X01(rs(3)) = '1', "T7 framing error");
        rd1(x"D202", rs);
        rd_v <= -10.0;
        wait for 2 ms;
        rs232_put(1200.0, x"11", true);
        rs232_put(1200.0, x"22", true);
        wait for 1 ms;
        rd1(x"D203", rs);  check(To_X01(rs(1)) = '1', "T7 overrun");
        rd1(x"D202", rs);
        wr1(x"D00B", x"00");

        ------------------------------------------------------------------ T8 Centronics
        report "INFO: T8 parallel port";
        busy <= '0';
        wr1(x"D008", x"81");
        wr1(x"D00F", x"59");
        wait for 1 us;
        same_outputs("T8 DATA = 4D");
        check(r_data = x"4D" and r_strobe = '1', "T8 RTL DATA = 4D, STROBE high");
        wr1(x"D008", x"C1");
        wait until r_strobe = '0' for 5 us;
        t0 := now;
        wait until r_strobe = '1' for 200 us;
        t1 := now - t0;
        check(t1 > 10 us and t1 < 40 us, "T8 RTL STROBE pulse " & time'image(t1));
        wait for 100 us;
        wr1(x"D008", x"81");
        wait until r_strobe = '0' for 300 us;
        check(r_strobe = '1', "T8 RTL no STROBE on the falling PC6");
        rd1(x"D00F", rs);
        busy <= '1';  wait for 1 us;
        rd1(x"D00F", rs);  check(To_X01(rs(7)) = '0', "T8 BUSY high: PB7 = 0");
        busy <= 'Z';  wait for 1 us;
        rd1(x"D00F", rs);
        busy <= '0';
        wr1(x"D008", x"21");  wait for 1 us;
        same_outputs("T8 INIT low");
        wr1(x"D008", x"A1");  wait for 1 us;
        same_outputs("T8 INIT high");

        ------------------------------------------------------------------ T9 low battery
        report "INFO: T9 low battery";
        soc_force <= 0.02;  r_lowbat <= '1';  wait for 100 us;
        rd1(x"D00E", rs);  check(To_X01(rs(5)) = '1', "T9 low battery: PA5 = 1");
        soc_force <= 0.8;  r_lowbat <= '0';  wait for 100 us;
        rd1(x"D00E", rs);  check(To_X01(rs(5)) = '0', "T9 battery good: PA5 = 0");

        ------------------------------------------------------------------ T11 divider
        report "INFO: T11 RTL HD14569B data sheet cases";
        u_a <= x"2";  u_b <= x"0";  wait for 1.2 ms;
        check(u_ratio = 2 and u_qhigh = 0, "T11 N = 2: ratio " & integer'image(u_ratio));
        u_a <= x"0";  u_b <= x"C";  wait for 1.2 ms;
        check(u_ratio = 192 and u_qhigh > 0, "T11 N = 192: ratio " & integer'image(u_ratio)
              & ", Q high for " & integer'image(u_qhigh));
        u_a <= x"0";  u_b <= x"0";  wait for 1.2 ms;
        check(u_ratio = 256, "T11 N = 0: ratio " & integer'image(u_ratio));
        u_ctla <= '1';  u_a <= x"9";  u_b <= x"1";  wait for 1.2 ms;
        check(u_ratio = 19, "T11 BCD 1,9: ratio " & integer'image(u_ratio));
        u_ctla <= '0';  u_cf <= '0';  u_a <= x"2";  wait for 1.2 ms;
        check(u_ratio = 256, "T11 CF = 0: ratio " & integer'image(u_ratio));
        u_cf <= '1';  u_a <= x"1";  u_b <= x"0";  wait for 1.2 ms;
        n0 := u_pes;  wait for 1 ms;
        check(u_pes = n0, "T11 N = 1: no PE OUT pulse");

        ------------------------------------------------------------------ end
        if fails = 0 then
            report "ALL CHECKS PASSED (" & integer'image(checks) & " checks)" severity note;
        else
            report "CHECKS FAILED: " & integer'image(fails) & " of " & integer'image(checks) severity error;
        end if;
        running <= false;
        wait for 1 us;
        stop;
        wait;
    end process;

end architecture tb;
