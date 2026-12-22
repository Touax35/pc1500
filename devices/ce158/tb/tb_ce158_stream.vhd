-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Testbench : tb_ce158_stream
-- File      : devices/ce158/tb/tb_ce158_stream.vhd
-- Purpose   : The CE-158 RTL with RS232_STREAM on its RS-232 port, at the clocks of
--             the Tang Nano 20K board (27 MHz, pOS = clk / 20). For each baud rate
--             and format, bytes go both ways at the same time through the bus
--             registers of the UART. No byte may be lost, and the UART must report
--             no framing, parity or overrun error.
-- Run       : tools/ce158_stream.sh
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_ce158_stream is
    generic (CLK_HZ : positive := 27_000_000; CPP : positive := 20);
end entity;

architecture tb of tb_ce158_stream is
    constant PER : time := 1 sec / CLK_HZ;
    subtype byte_t is std_logic_vector(7 downto 0);
    type bytes_t is array (natural range <>) of byte_t;
    constant H2C : bytes_t(0 to 5) := (x"55", x"A3", x"00", x"FF", x"0D", x"41");
    constant C2H : bytes_t(0 to 5) := (x"AA", x"FF", x"00", x"5C", x"11", x"80");

    signal clk, phi : std_logic := '0';
    signal reset    : std_logic := '1';
    signal ad       : std_logic_vector(15 downto 0) := (others => '0');
    signal di, do   : byte_t := (others => '0');
    signal doe, irq : std_logic;
    signal me1      : std_logic := '0';
    signal rw       : std_logic := '1';
    signal txd, rxd, uclk : std_logic;
    signal cr, c2h_d, h2c_d : byte_t;
    signal c2h_v, h2c_v, h2c_r : std_logic := '0';
    signal sent     : natural := 0;         -- bytes that the stream took
    signal send_to  : natural := 0;
    signal got      : bytes_t(0 to 255) := (others => x"00");
    signal ngot     : natural := 0;
begin
    clk <= not clk after PER / 2;
    process (clk)
        variable n : natural := 0;
    begin
        if rising_edge(clk) then
            if n = CPP / 2 - 1 then n := 0; phi <= not phi; else n := n + 1; end if;
        end if;
    end process;

    dut : entity work.CE158
        generic map (CLK_HZ => CLK_HZ)
        port map (clk => clk, RESET => reset, PHI_OS => phi, AD => ad, DI => di, DO => do, DOE => doe,
                  ME1 => me1, RW => rw, DME0 => '0', PV => '0', PU => '0', INT_I => irq, INT_O => irq,
                  TXD => txd, RXD => rxd, RTS_O => open, CTS_I => '1', DSR_I => '1', DCD_I => '1',
                  DTR_O => open, DATA => open, STROBE_n => open, BUSY => '1', INIT_n => open,
                  MON_UARTCLK => uclk, MON_UART_CR => cr);
    host : entity work.RS232_STREAM
        port map (clk => clk, RESET => reset, UARTCLK => uclk, CR => cr, TXD => txd, RXD => rxd,
                  C2H_DATA => c2h_d, C2H_VALID => c2h_v,
                  H2C_DATA => h2c_d, H2C_VALID => h2c_v, H2C_READY => h2c_r);

    h2c_d <= H2C(sent mod H2C'length);
    h2c_v <= '1' when sent < send_to else '0';
    process (clk) begin
        if rising_edge(clk) then
            if h2c_v = '1' and h2c_r = '1' then sent <= sent + 1; end if;
            if c2h_v = '1' then got(ngot) <= c2h_d; ngot <= ngot + 1; end if;
        end if;
    end process;

    test : process
        variable checks, fails : natural := 0;
        procedure check (c : boolean; m : string) is
        begin
            checks := checks + 1;
            if c then report "PASS: " & m; else fails := fails + 1; report "FAIL: " & m severity error; end if;
        end procedure;
        procedure cycle (a : std_logic_vector(15 downto 0); w : boolean; v : byte_t; q : out byte_t) is
        begin
            wait until falling_edge(phi);
            ad <= a; me1 <= '1';
            wait until rising_edge(phi);
            if w then rw <= '0'; di <= v; end if;
            wait until rising_edge(phi);
            q := do;
            wait until rising_edge(clk); wait until rising_edge(clk);
            me1 <= '0'; rw <= '1';
        end procedure;
        procedure wr (a : std_logic_vector(15 downto 0); v : byte_t) is variable q : byte_t;
        begin cycle(a, true, v, q); end procedure;

        -- n = divider / 2: PA6 = bit 0, PA7 = bit 1, PC0..PC4 = bits 2..6
        procedure run (baud, n : natural; c : byte_t; name : string) is
            variable nv     : std_logic_vector(6 downto 0) := std_logic_vector(to_unsigned(n, 7));
            variable st, q  : byte_t;
            variable mask   : byte_t := (others => '0');
            variable s0, g0 : natural;
            variable tx, rx : natural := 0;
            variable bad    : natural := 0;
            variable errs   : byte_t := x"00";
            variable t_end  : time;
            constant K      : natural := H2C'length;
        begin
            wr(x"D00E", nv(1 downto 0) & "000000");
            wr(x"D008", "101" & nv(6 downto 2));
            wr(x"D201", c);
            cycle(x"D202", false, x"00", q);                -- drop an old character
            for i in 0 to 4 + to_integer(unsigned(c(4 downto 3))) loop mask(i) := '1'; end loop;
            s0 := sent; g0 := ngot;
            send_to <= sent + K;
            t_end := now + 14 * (K + 2) * (1 sec / baud);
            while (tx < K or rx < K or ngot < g0 + K) and now < t_end loop
                cycle(x"D203", false, x"00", st);
                if st(0) = '1' then
                    errs := errs or st;
                    cycle(x"D202", false, x"00", q);
                    if rx < K and q /= (H2C((s0 + rx) mod K) and mask) then bad := bad + 1; end if;
                    rx := rx + 1;
                end if;
                if st(7) = '1' and tx < K then wr(x"D200", C2H(tx)); tx := tx + 1; end if;
                wait for 1 sec / baud / 4;
            end loop;
            check(rx = K and bad = 0 and (errs and x"0E") = x"00",
                  name & " host to CE-158: " & integer'image(rx) & " bytes, " & integer'image(bad)
                  & " wrong, error bits " & to_hstring(errs and x"0E"));
            bad := 0;
            for i in 0 to K - 1 loop
                if got(g0 + i) /= (C2H(i) and mask) then bad := bad + 1; end if;
            end loop;
            check(ngot = g0 + K and bad = 0,
                  name & " CE-158 to host: " & integer'image(ngot - g0) & " bytes, " & integer'image(bad) & " wrong");
            wait for 3 * (1 sec / baud);
        end procedure;
    begin
        wait for 50 * PER * CPP;
        reset <= '0';
        send_to <= 1;
        wait for 2 ms;
        check(sent = 0, "a host byte waits until the CE-158 writes its control register");
        send_to <= 0;
        wr(x"D00C", x"C3"); wr(x"D00D", x"7F"); wr(x"D009", x"00");
        -- 153600 / (16 * baud) = 2n
        run(4800, 1,  x"19", "4800 8N1");
        run(2400, 2,  x"19", "2400 8N1");
        run(2400, 2,  x"1D", "2400 8N2");
        run(2400, 2,  x"1A", "2400 8E1");
        run(2400, 2,  x"18", "2400 8O1");
        run(2400, 2,  x"12", "2400 7E1");
        run(2400, 2,  x"14", "2400 7O2");
        run(2400, 2,  x"09", "2400 6N1");
        run(2400, 2,  x"02", "2400 5E1");
        run(1200, 4,  x"19", "1200 8N1");
        run(300,  16, x"12", "300 7E1");
        run(110,  44, x"1D", "110 8N2");
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & " checks)";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        stop;
        wait;
    end process;
end architecture;
