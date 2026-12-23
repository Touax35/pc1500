-- SPDX-License-Identifier: GPL-3.0-or-later
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ce150_link is end entity;

architecture sim of tb_ce150_link is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal xs, xd, ys, yd, pen, txv, txr, rxv, rxr, key, bat : std_logic := '0';
    signal color : std_logic_vector(1 downto 0) := "00";
    signal txd, rxd : std_logic_vector(7 downto 0) := (others => '0');
    type bytes_t is array (0 to 63) of std_logic_vector(7 downto 0);
    signal got : bytes_t;
    signal n : natural := 0;
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 5 ns;
    dut : entity work.CE150_link
        generic map (FLUSH_CLKS => 1000)
        port map (clk => clk, RESET => reset, X_STEP => xs, X_DIR => xd, Y_STEP => ys, Y_DIR => yd,
                  PEN => pen, COLOR => color, TX_DATA => txd, TX_VALID => txv, TX_READY => txr,
                  RX_DATA => rxd, RX_VALID => rxv, RX_READY => rxr, FEED_KEY => key, LOWBAT => bat);

    -- the stream takes a byte every second clock
    process (clk) begin
        if rising_edge(clk) then
            txr <= not txr;
            if txv = '1' and txr = '1' then got(n) <= txd; n <= n + 1; end if;
        end if;
    end process;

    process
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
        procedure step(x, y : integer) is
        begin
            wait until rising_edge(clk);
            if x /= 0 then xs <= '1'; if x > 0 then xd <= '1'; else xd <= '0'; end if; end if;
            if y /= 0 then ys <= '1'; if y > 0 then yd <= '1'; else yd <= '0'; end if; end if;
            wait until rising_edge(clk);
            xs <= '0'; ys <= '0';
            wait for 30 ns;
        end procedure;
        variable base : natural;
    begin
        wait for 50 ns; reset <= '0'; wait for 50 ns;
        pen <= '1'; color <= "10"; wait for 100 ns;
        base := n;
        step(1, 0); step(1, 0); step(1, 0);
        wait for 15 us;
        chk("one packet of 3 bytes after the timer", n = base + 3);
        chk("byte 0: start, color 2, pen down", got(base) = x"D0");
        chk("byte 1: dx = 3", got(base + 1) = x"03");
        chk("byte 2: dy = 0", got(base + 2) = x"00");
        base := n;
        for i in 1 to 70 loop step(0, -1); end loop;
        wait for 15 us;
        chk("saturation: two packets", n = base + 6);
        chk("first dy = -60", got(base + 2) = x"44");
        chk("second dy = -10", got(base + 5) = x"76");
        base := n;
        step(5, 5);
        pen <= '0';
        wait for 15 us;
        chk("pen change flushes with the old pen state", n = base + 3 and got(base) = x"D0"
            and got(base + 1) = x"01" and got(base + 2) = x"01");
        base := n;
        step(-2, 0); wait for 15 us;
        chk("new packet has the new pen state", got(base) = x"C0" and got(base + 1) = x"7F");
        rxd <= x"A1"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A1: feed key pressed", key = '1');
        rxd <= x"A0"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A0: feed key released", key = '0');
        rxd <= x"B1"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host B1: battery low", bat = '1');
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
