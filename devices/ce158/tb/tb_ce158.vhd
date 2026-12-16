-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Testbench : tb_ce158
-- File      : devices/ce158/tb/tb_ce158.vhd
-- Purpose   : Self-checking test of the CE-158 board model (devices/ce158/sim/CE158.vhd).
--             The testbench plays the PC-1500 (bus cycles, pOS, VCC, DME0, PV, PU,
--             the 100 ohm pull-down on INT), the RS-232 host and the printer.
-- Run       : tools/ce158_sim.sh            (prints PASS/FAIL per check)
-- Output    : one "PASS:" or "FAIL:" line per check, then "ALL CHECKS PASSED" or
--             "CHECKS FAILED: n".
--
-- Bus cycle (as in components/tb/VC/vcCPUbus.vhd for the LH5810): address and ME are set
-- TCO after a pOS falling edge, R/W and write data TCO after the next rising
-- edge, read data is taken at the rising edge after that, then everything is
-- released TCO later.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_ce158 is
end entity tb_ce158;

architecture tb of tb_ce158 is

    constant T_POS : time := 770 ns;         -- pOS, 1.3 MHz (2.6 MHz / 2)
    constant TCO   : time := 60 ns;          -- CPU output delay after a pOS edge

    signal vcc      : real := 0.0;
    signal phi      : std_logic := '0';
    signal ad       : std_logic_vector(15 downto 0) := (others => '0');
    signal d        : std_logic_vector(7 downto 0) := (others => 'Z');
    signal me1, me0 : std_logic := '0';
    signal rw       : std_logic := '1';
    signal dme0     : std_logic := '0';
    signal pv, pu   : std_logic := '0';
    signal int_net  : std_logic;

    signal td_v, rts_v, dtr_v : real;
    signal rd_v               : real := -10.0;   -- host idles at mark
    signal cts_v, dsr_v, dcd_v : real := 0.0;   -- open

    signal data      : std_logic_vector(8 downto 1);
    signal strobe_n  : std_logic;
    signal busy      : std_logic := '0';
    signal init_n    : std_logic;

    signal v_adapter : real := 0.0;
    signal power_sw  : std_logic := '1';
    signal soc_force : real := -1.0;

    signal running   : boolean := true;

    -- board monitor outputs
    signal vc_pos, vc_neg, vdd, vbat, i_chg : real;
    signal por_reset, div_q : std_logic;
    signal td_space_t : time := 0 ns;             -- last time TD went to space (> +3 V)

    -- T11: a second HD14569B on its own clock, to test the data sheet cases
    signal u_clk      : std_logic := '0';
    signal u_a, u_b   : std_logic_vector(3 downto 0) := x"0";
    signal u_ctla, u_ctlb : std_logic := '0';
    signal u_cf       : std_logic := '1';
    signal u_pe, u_q  : std_logic;
    signal u_ratio    : natural := 0;             -- clocks between the last two PE OUT pulses
    signal u_qhigh    : natural := 0;             -- clocks with Q high since the last PE OUT pulse

begin

    phi <= not phi after T_POS / 2 when running else phi;
    int_net <= 'L';                               -- PC-1500: 100 ohm to GND on INT

    dut : entity work.CE158
        port map (VCC => vcc, PHI_OS => phi, AD => ad, D => d, ME1 => me1, RW => rw,
                  DME0 => dme0, PV => pv, PU => pu, INT => int_net,
                  TD_V => td_v, RD_V => rd_v, RTS_V => rts_v, CTS_V => cts_v,
                  DSR_V => dsr_v, DCD_V => dcd_v, DTR_V => dtr_v,
                  DATA => data, STROBE_n => strobe_n, BUSY => busy, INIT_n => init_n,
                  V_ADAPTER => v_adapter, POWER_SW => power_sw, BATT_SOC_FORCE => soc_force,
                  MON_VC_POS => vc_pos, MON_VC_NEG => vc_neg, MON_VDD => vdd, MON_VBAT => vbat,
                  MON_I_CHG => i_chg, MON_RESET => por_reset, MON_UARTCLK => div_q);

    u_clk <= not u_clk after 1 us when running else u_clk;
    u_div : entity work.HD14569B
        port map (CLK => u_clk, DP_A => u_a, DP_B => u_b, CTL_A => u_ctla, CTL_B => u_ctlb,
                  CF => u_cf, PE_OUT => u_pe, Q => u_q);

    u_meas : process (u_clk)
        variable n, qh : natural := 0;
    begin
        if rising_edge(u_clk) then
            n := n + 1;
            if u_q = '1' then qh := qh + 1; end if;
            if u_pe = '1' then
                u_ratio <= n;  u_qhigh <= qh;  n := 0;  qh := 0;
            end if;
        end if;
    end process;

    -- Time of the last mark-to-space edge on TD, so the decoder can start late.
    td_edge : process (td_v)
        variable was_space : boolean := false;
    begin
        if td_v > 3.0 and not was_space then td_space_t <= now; end if;
        was_space := td_v > 3.0;
    end process;

    test : process
        variable fails, checks : natural := 0;
        variable r     : std_logic_vector(7 downto 0);
        variable t0, t1 : time;
        variable ok    : boolean;
        variable c_byte : std_logic_vector(7 downto 0);
        variable c_par, c_stp, c_lv : boolean;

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

        procedure cycle (addr : in std_logic_vector(15 downto 0); wr : in boolean;
                         wdata : in std_logic_vector(7 downto 0); in_me0 : in boolean;
                         rdata : out std_logic_vector(7 downto 0)) is
        begin
            wait until falling_edge(phi);
            wait for TCO;
            ad <= addr;  rw <= '1';
            if in_me0 then me0 <= '1'; dme0 <= '1'; else me1 <= '1'; end if;
            wait until rising_edge(phi);
            wait for TCO;
            if wr then rw <= '0'; d <= wdata; end if;
            wait until rising_edge(phi);
            rdata := d;
            wait for TCO;
            me0 <= '0';  dme0 <= '0';  me1 <= '0';  rw <= '1';  d <= (others => 'Z');
        end procedure;

        procedure wr1 (addr : std_logic_vector(15 downto 0); v : std_logic_vector(7 downto 0)) is
            variable dummy : std_logic_vector(7 downto 0);
        begin
            cycle(addr, true, v, false, dummy);
        end procedure;

        procedure rd1 (addr : std_logic_vector(15 downto 0); v : out std_logic_vector(7 downto 0)) is
        begin
            cycle(addr, false, x"00", false, v);
        end procedure;

        procedure rd0 (addr : std_logic_vector(15 downto 0); v : out std_logic_vector(7 downto 0)) is
        begin
            cycle(addr, false, x"00", true, v);
        end procedure;

        function bit_time (baud : real) return time is
        begin
            return integer(1.0e9 / baud) * 1 ns;
        end function;

        -- Decode one character from TD_V (RS-232: mark < -3 V = 1, space > +3 V = 0).
        procedure rs232_get (baud : real; nbits : natural; with_parity : boolean;
                             byte : out std_logic_vector(7 downto 0);
                             par, stop_ok, levels_ok : out boolean) is
            constant TB : time := bit_time(baud);
            variable b  : std_logic_vector(7 downto 0) := (others => '0');
            variable lv : boolean := true;
        begin
            if td_v <= 3.0 then
                wait until td_v > 3.0 for 30 ms;
            end if;
            wait for 0 ns;                             -- let td_space_t update
            wait for td_space_t + TB / 2 - now;
            lv := td_v > 5.0;                          -- start bit level
            for i in 0 to nbits - 1 loop
                wait for TB;
                if td_v < -3.0 then b(i) := '1'; elsif td_v > 3.0 then b(i) := '0'; else b(i) := 'X'; end if;
                lv := lv and abs (td_v) > 5.0;
            end loop;
            par := false;
            if with_parity then
                wait for TB;
                par := td_v < -3.0;
            end if;
            wait for TB;
            stop_ok := td_v < -5.0;
            byte := b;
            levels_ok := lv;
        end procedure;

        -- Send one 8N1 character on RD_V (+10 V space, -10 V mark).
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

        -- Period of the UART clock (time between two rising edges of the divider).
        procedure clk_period (p : out time) is
            variable a : time;
        begin
            wait until rising_edge(div_q) for 5 ms;
            wait until rising_edge(div_q) for 5 ms;
            a := now;
            wait until rising_edge(div_q) for 5 ms;
            p := now - a;
        end procedure;

        function near (a, b, tol : time) return boolean is
        begin
            return a >= b - tol and a <= b + tol;
        end function;

        function img (v : real) return string is
        begin
            return real'image(v);
        end function;

    begin
        d <= (others => 'Z');
        ------------------------------------------------------------------ T0 power-up
        report "INFO: T0 power-up";
        for i in 1 to 20 loop                    -- VCC ramps to 5 V in 1 ms
            vcc <= 0.25 * real(i);
            wait for 50 us;
        end loop;
        wait until por_reset = '0' for 30 ms;
        t0 := now;
        check(por_reset = '0' and t0 > 4 ms and t0 < 15 ms,
              "T0 power-on reset released after " & time'image(t0) & " (RC 10 ms)");
        wait for 30 ms - now;
        check(vc_pos > 8.0 and vc_neg < -8.0,
              "T0 converter Vc+ = " & img(vc_pos) & " V, Vc- = " & img(vc_neg) & " V");
        check(vdd > 4.9 and vdd < 5.1, "T0 regulator VDD = " & img(vdd) & " V");
        check(td_v < -5.0, "T0 TD idles at mark: " & img(td_v) & " V");
        check(dtr_v < -5.0 and rts_v < -5.0, "T0 DTR/RTS off while PA is input (pull-ups)");

        ------------------------------------------------------------------ T1 ROM
        report "INFO: T1 ROM";
        pv <= '1';  pu <= '0';
        ok := true;
        for i in 0 to 4 loop
            rd0(std_logic_vector(to_unsigned(16#8000# + i, 16)), r);
            case i is
                when 0 => ok := ok and r = x"55";
                when 1 => ok := ok and r = x"08";
                when 2 => ok := ok and r = x"43";
                when 3 => ok := ok and r = x"4F";
                when others => ok := ok and r = x"4D";
            end case;
        end loop;
        check(ok, "T1 ROM header at 8000 = 55 08 43 4F 4D (""U"", 08, ""COM"")");
        rd0(x"82EC", r);  check(r = x"FD", "T1 low bank (PU=0) 82EC = FD, read " & hex(r));
        rd0(x"82EF", r);  check(r = x"78", "T1 low bank (PU=0) 82EF = 78, read " & hex(r));
        pu <= '1';
        rd0(x"82EC", r);  check(r = x"EB", "T1 high bank (PU=1) 82EC = EB, read " & hex(r));
        rd0(x"82EF", r);  check(r = x"08", "T1 high bank (PU=1) 82EF = 08, read " & hex(r));
        pu <= '0';  pv <= '0';
        rd0(x"8000", r);  check(r = "ZZZZZZZZ", "T1 ROM off the bus when PV = 0");
        pv <= '1';
        rd0(x"A000", r);  check(r = "ZZZZZZZZ", "T1 ROM off the bus at A000 (OE2 = A13)");
        rd1(x"8000", r);  check(r = "ZZZZZZZZ", "T1 ROM off the bus in ME1");

        ------------------------------------------------------------------ T2 LH5811
        report "INFO: T2 LH5811 set-up (firmware values)";
        wr1(x"D00C", x"C3");                      -- DDA: PA0, PA1, PA6, PA7 out
        wr1(x"D00D", x"7F");                      -- DDB: PB0-PB6 out
        wr1(x"D00E", x"03");                      -- PA: DTR, RTS off; 1200 baud bits 0
        wr1(x"D00F", x"FF");
        wr1(x"D008", x"A1");                      -- PC: 1200 baud, INIT high
        rd1(x"D00C", r);  check(r = x"C3", "T2 DDA reads back C3, read " & hex(r));
        rd1(x"D008", r);  check(r = x"A1", "T2 PC (OPC) reads back A1, read " & hex(r));

        ------------------------------------------------------------------ T3 DTR/RTS
        report "INFO: T3 DTR and RTS";
        wait for 20 us;
        check(dtr_v < -5.0 and rts_v < -5.0, "T3 PA0 = PA1 = 1: DTR, RTS negative (off)");
        wr1(x"D00E", x"00");  wait for 20 us;
        check(dtr_v > 5.0 and rts_v > 5.0,
              "T3 PA0 = PA1 = 0: DTR = " & img(dtr_v) & " V, RTS = " & img(rts_v) & " V (on)");
        wr1(x"D00E", x"02");  wait for 20 us;
        check(dtr_v > 5.0 and rts_v < -5.0, "T3 PA = 02: DTR on, RTS off");
        wr1(x"D00E", x"00");

        ------------------------------------------------------------------ T4 handshake inputs
        report "INFO: T4 CTS, CD, DSR, low battery";
        rd1(x"D00E", r);
        check(To_X01(r(4 downto 2)) = "111" and To_X01(r(5)) = '0',
              "T4 open CTS/CD/DSR read 1 (not ready), battery good: PA = " & hex(r));
        cts_v <= 10.0;  dsr_v <= 10.0;  dcd_v <= 10.0;  wait for 20 us;
        rd1(x"D00E", r);
        check(To_X01(r(4 downto 2)) = "000", "T4 CTS/CD/DSR at +10 V read 0: PA = " & hex(r));
        cts_v <= -10.0;  wait for 20 us;
        rd1(x"D00E", r);
        check(To_X01(r(4 downto 2)) = "001", "T4 CTS at -10 V reads 1 (bit 2): PA = " & hex(r));
        dcd_v <= 1.5;  wait for 20 us;           -- inside the hysteresis band
        rd1(x"D00E", r);
        check(To_X01(r(3)) = '0', "T4 CD at 1.5 V keeps its state (hysteresis 1.0-2.0 V)");
        dcd_v <= 0.5;  wait for 20 us;
        rd1(x"D00E", r);
        check(To_X01(r(3)) = '1', "T4 CD at 0.5 V reads 1");
        cts_v <= 10.0;  dcd_v <= 10.0;

        ------------------------------------------------------------------ T5 baud rates
        report "INFO: T5 baud rate divider (153.6 kHz / N)";
        clk_period(t1);
        check(near(t1, 52083 ns, 200 ns), "T5 1200 bd (PC=A1): UART clock period " & time'image(t1) & " (N = 8)");
        wr1(x"D00E", x"80");  wr1(x"D008", x"A0");
        clk_period(t1);
        check(near(t1, 26042 ns, 200 ns), "T5 2400 bd (PA7=1, PC=A0): period " & time'image(t1) & " (N = 4)");
        wr1(x"D00E", x"40");
        clk_period(t1);
        check(near(t1, 13021 ns, 200 ns), "T5 4800 bd (PA6=1, PC=A0): period " & time'image(t1) & " (N = 2)");
        wr1(x"D00E", x"00");  wr1(x"D008", x"AB");
        clk_period(t1);
        check(near(t1, 572917 ns, 500 ns), "T5 110 bd (PC=AB): period " & time'image(t1) & " (N = 88)");
        wr1(x"D008", x"B8");
        clk_period(t1);
        check(near(t1, 1250 us, 1 us), "T5 50 bd (PC=B8): period " & time'image(t1) & " (N = 192)");
        wr1(x"D008", x"A1");                      -- back to 1200 bd
        -- The HD14569B takes a new N only when it reloads, so the period running
        -- at 50 bd (1.25 ms) finishes first. Let it settle before sending.
        wait for 2 ms;
        clk_period(t1);
        check(near(t1, 52083 ns, 200 ns), "T5 back to 1200 bd: period " & time'image(t1));

        ------------------------------------------------------------------ T6 UART transmit
        report "INFO: T6 UART transmit";
        wr1(x"D201", x"19");                      -- 8 bits, 1 stop, parity inhibit
        rd1(x"D203", r);
        check(r = x"C0", "T6 status after set-up = C0 (THRE, TSRE), read " & hex(r));
        wr1(x"D200", x"55");
        rd1(x"D203", r);
        check(To_X01(r(7)) = '0' or To_X01(r(6)) = '0', "T6 THRE/TSRE drop after a write, status " & hex(r));
            rs232_get(1200.0, 8, false, c_byte, c_par, c_stp, c_lv);
            check(c_byte = x"55" and c_stp, "T6 TD 8N1 1200 bd: received " & hex(c_byte) & " (expect 55), stop bit ok");
            check(c_lv, "T6 TD levels beyond +/-5 V");
            wait for 2 ms;
            rd1(x"D203", r);
            check(r = x"C0", "T6 status after the frame = C0, read " & hex(r));

            wr1(x"D201", x"12");                  -- 7 bits, even parity, 1 stop
            wr1(x"D200", x"41");
            rs232_get(1200.0, 7, true, c_byte, c_par, c_stp, c_lv);
            check(c_byte = x"41" and not c_par and c_stp,
                  "T6 TD 7E1: received " & hex(c_byte) & " (expect 41), parity bit 0 (even), stop ok");
            wr1(x"D200", x"43");                  -- 'C' = 1000011: three ones, parity 1
            rs232_get(1200.0, 7, true, c_byte, c_par, c_stp, c_lv);
            check(c_byte = x"43" and c_par, "T6 TD 7E1: received " & hex(c_byte) & " (expect 43), parity bit 1");
        wait for 2 ms;

        ------------------------------------------------------------------ T7 UART receive, interrupt
        report "INFO: T7 UART receive and interrupt";
        wr1(x"D201", x"19");
        wr1(x"D00A", x"01");                      -- MSK: IRQ enabled
        rd1(x"D202", r);                          -- empty the receiver
        wr1(x"D00B", x"00");                      -- clear IF
        wait for 5 us;
        check(To_X01(int_net) = '0', "T7 INT low before reception");
        rd1(x"DE00", r);
        check(To_X01(r(7)) = '1', "T7 interrupt ID DE00 bit 7 = 1 (no interrupt), D7..D0 = " & to_string(r));
        rs232_put(1200.0, x"A5", true);
        wait for 1 ms;
        check(To_X01(int_net) = '1', "T7 INT high after a character (DA -> IRQ -> LH5811 INT)");
        rd1(x"DE00", r);
        check(To_X01(r(7)) = '0', "T7 DE00 bit 7 = 0 (interrupt from the CE-158), D7..D0 = " & to_string(r));
        rd1(x"D203", r);
        check(To_X01(r(0)) = '1' and To_X01(r(3)) = '0', "T7 status DA = 1, FE = 0: " & hex(r));
        rd1(x"D202", r);
        check(r = x"A5", "T7 RHR = " & hex(r) & " (expect A5)");
        rd1(x"D203", r);
        check(To_X01(r(0)) = '0', "T7 DA cleared by the data read: " & hex(r));
        wr1(x"D00B", x"00");
        wait for 5 us;
        check(To_X01(int_net) = '0', "T7 INT low after IF is cleared");

        rs232_put(1200.0, x"3C", false);          -- stop bit missing
        wait for 1 ms;
        rd1(x"D203", r);
        check(To_X01(r(3)) = '1', "T7 framing error flagged: status " & hex(r));
        rd1(x"D202", r);
        check(r = x"3C", "T7 RHR = " & hex(r) & " (expect 3C)");
        rd_v <= -10.0;
        wait for 2 ms;
        rs232_put(1200.0, x"11", true);
        rs232_put(1200.0, x"22", true);           -- DA still set: overrun
        wait for 1 ms;
        rd1(x"D203", r);
        check(To_X01(r(1)) = '1', "T7 overrun error flagged: status " & hex(r));
        rd1(x"D202", r);
        check(r = x"22", "T7 RHR holds the last character 22, read " & hex(r));
        wr1(x"D00B", x"00");

        ------------------------------------------------------------------ T8 Centronics
        report "INFO: T8 parallel port";
        busy <= '0';
        -- firmware: PC = PC and 9F (PC5 = PC6 = 0); A = not 4D = B2;
        -- PC5 = carry (0, so PC5 stays 0); PB = B2 >> 1 = 59; PC6 pulse
        wr1(x"D008", x"81");
        wr1(x"D00F", x"59");
        wait for 1 us;
        check(To_X01(data) = x"4D", "T8 DATA1-8 = " & hex(data) & " (expect 4D)");
        check(strobe_n = '1', "T8 STROBE high at rest");
        wr1(x"D008", x"C1");                      -- PC6 = 1
        wait until strobe_n = '0' for 5 us;
        t0 := now;
        check(strobe_n = '0', "T8 STROBE falls after PC6 rises");
        wait until strobe_n = '1' for 200 us;
        t1 := now - t0;
        check(t1 > 10 us and t1 < 40 us, "T8 STROBE pulse " & time'image(t1) & " (RC 15 us one-shot)");
        wait for 100 us;
        wr1(x"D008", x"81");                      -- PC6 = 0
        wait until strobe_n = '0' for 300 us;
        check(strobe_n = '1', "T8 no STROBE pulse on the falling PC6");
        rd1(x"D00F", r);
        check(To_X01(r(7)) = '1', "T8 BUSY low: PB7 = 1 (ready)");
        busy <= '1';  wait for 1 us;
        rd1(x"D00F", r);
        check(To_X01(r(7)) = '0', "T8 BUSY high: PB7 = 0 (busy)");
        busy <= 'Z';  wait for 1 us;
        rd1(x"D00F", r);
        check(To_X01(r(7)) = '0', "T8 BUSY open: pull-up, PB7 = 0 (busy)");
        busy <= '0';
        wr1(x"D008", x"21");  wait for 1 us;
        check(init_n = '0', "T8 PC7 = 0: INIT low");
        wr1(x"D008", x"A1");  wait for 1 us;
        check(init_n = '1', "T8 PC7 = 1: INIT high");

        ------------------------------------------------------------------ T9 battery
        report "INFO: T9 battery and adapter";
        check(i_chg < 0.01, "T9 no charge current without the adapter");
        soc_force <= 0.02;  wait for 100 us;
        rd1(x"D00E", r);
        check(To_X01(r(5)) = '1', "T9 low battery: PA5 = 1, PA = " & hex(r));
        check(vdd > 4.9, "T9 VDD still regulated with a low battery: " & img(vdd) & " V");
        v_adapter <= 7.5;  wait for 100 us;
        check(i_chg > 5.0, "T9 adapter 7.5 V charges the pack: " & img(i_chg) & " mA");
        rd1(x"D00E", r);
        check(To_X01(r(5)) = '0', "T9 adapter present: PA5 = 0");
        v_adapter <= 0.0;  soc_force <= 0.8;  wait for 100 us;

        ------------------------------------------------------------------ T10 power switch off
        report "INFO: T10 power switch off";
        power_sw <= '0';
        wait for 100 us;
        wait until rising_edge(div_q) for 2 ms;
        check(not div_q'event, "T10 no UART clock with the switch off");
        wait for 30 ms;
        check(vdd < 4.5, "T10 VDD falls: " & img(vdd) & " V");
        check(abs (td_v) < 3.0, "T10 TD driver unpowered: " & img(td_v) & " V");

        ------------------------------------------------------------------ T11 divider data sheet cases
        report "INFO: T11 HD14569B data sheet cases";
        u_a <= x"2";  u_b <= x"0";  wait for 1.2 ms;
        check(u_ratio = 2, "T11 binary N = 2 (minimum): ratio " & integer'image(u_ratio));
        check(u_qhigh = 0, "T11 Q inactive while P7 = 0");
        u_a <= x"0";  u_b <= x"C";  wait for 1.2 ms;
        check(u_ratio = 192, "T11 binary N = 192 (50 baud): ratio " & integer'image(u_ratio));
        check(u_qhigh > 0, "T11 Q active with P7 = 1: high for " & integer'image(u_qhigh));
        u_a <= x"0";  u_b <= x"0";  wait for 1.2 ms;
        check(u_ratio = 256, "T11 binary N = 0 gives the full count: ratio " & integer'image(u_ratio));
        u_ctla <= '1';  u_a <= x"9";  u_b <= x"1";  wait for 1.2 ms;
        check(u_ratio = 19, "T11 CTL A = 1 (BCD): DP 1,9 gives 19: ratio " & integer'image(u_ratio));
        u_ctla <= '0';  u_cf <= '0';  u_a <= x"2";  wait for 1.2 ms;
        check(u_ratio = 256, "T11 CF = 0 ignores the preset: ratio " & integer'image(u_ratio));
        u_cf <= '1';  u_a <= x"1";  u_b <= x"0";  wait for 100 us;
        wait until rising_edge(u_pe) for 1 ms;
        check(not u_pe'event, "T11 N = 1 (illegal): no PE OUT pulse");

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
