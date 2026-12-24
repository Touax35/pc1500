-- SPDX-License-Identifier: GPL-3.0-or-later
-- Testbench of CE150_link: packet bytes, flush rules and the bytes from the host.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ce150_link is end entity;

architecture sim of tb_ce150_link is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal xs, xd, ys, yd, pen, txv, txr, rxv, rxr, key, bat : std_logic := '0';
    signal prt : std_logic;
    signal color : std_logic_vector(1 downto 0) := "00";
    signal ttd, trd : std_logic_vector(7 downto 0) := (others => '0');
    signal ttv, trv : std_logic := '0';
    signal relay : std_logic_vector(1 downto 0) := "00";
    signal fill : unsigned(4 downto 0) := (others => '0');
    signal txd, rxd : std_logic_vector(7 downto 0) := (others => '0');
    type bytes_t is array (0 to 127) of std_logic_vector(7 downto 0);
    signal got : bytes_t;
    signal n : natural := 0;
    signal fails, checks : natural := 0;
    signal stall : std_logic := '0';
begin
    clk <= not clk after 5 ns;
    dut : entity work.CE150_link
        generic map (FLUSH_CLKS => 1000)
        port map (clk => clk, RESET => reset, X_STEP => xs, X_DIR => xd, Y_STEP => ys, Y_DIR => yd,
                  PEN => pen, COLOR => color, TX_DATA => txd, TX_VALID => txv, TX_READY => txr,
                  RX_DATA => rxd, RX_VALID => rxv, RX_READY => rxr, FEED_KEY => key, PRINT_SW => prt, LOWBAT => bat,
                  TAPE_TX_DATA => ttd, TAPE_TX_VALID => ttv, TAPE_RX_DATA => trd, TAPE_RX_VALID => trv,
                  RELAY => relay, FILL => fill);

    -- the stream takes a byte every second clock
    process (clk) begin
        if rising_edge(clk) then
            txr <= not txr and not stall;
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
        -- corners: each straight run has its own packet
        base := n;
        for i in 1 to 3 loop step(1, 0); end loop;
        for i in 1 to 3 loop step(0, 1); end loop;
        wait for 15 us;
        chk("a corner gives two packets", n = base + 6);
        chk("the run before the corner is 3,0", got(base + 1) = x"03" and got(base + 2) = x"00");
        chk("the run after the corner is 0,3", got(base + 4) = x"00" and got(base + 5) = x"03");
        base := n;
        stall <= '1';
        for i in 1 to 5 loop step(1, 0); step(0, 1); end loop;
        wait for 15 us;
        stall <= '0';
        wait for 3 us;
        chk("runs wait in the queue while the stream stalls", n = base + 30);
        chk("the queue keeps the order", got(base + 1) = x"01" and got(base + 5) = x"01"
            and got(base + 28) = x"00" and got(base + 29) = x"01");
        rxd <= x"A1"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A1: feed key pressed", key = '1');
        rxd <= x"A0"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A0: feed key released", key = '0');
        chk("PRINT switch starts in the P position", prt = '1');
        rxd <= x"A2"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A2: PRINT switch on the dot side", prt = '0');
        rxd <= x"A3"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host A3: PRINT switch on the P side", prt = '1');
        rxd <= x"B1"; rxv <= '1'; wait for 10 ns; rxv <= '0'; wait for 20 ns;
        chk("host B1: battery low", bat = '1');
        -- tape
        base := n;
        wait until rising_edge(clk); ttd <= x"A5"; ttv <= '1'; wait until rising_edge(clk); ttv <= '0';
        wait for 3 us;
        chk("tape byte packet 81 25 01", n = base + 3 and got(base) = x"81" and got(base + 1) = x"25" and got(base + 2) = x"01");
        base := n;
        relay <= "01"; wait for 3 us;
        chk("state packet 82 01 00 on a relay change", n = base + 3 and got(base) = x"82" and got(base + 1) = x"01" and got(base + 2) = x"00");
        base := n;
        fill <= to_unsigned(9, 5); wait for 3 us;
        chk("state packet 82 01 09 on a queue change", n = base + 3 and got(base + 1) = x"01" and got(base + 2) = x"09");
        wait until rising_edge(clk); rxd <= x"C1"; rxv <= '1'; wait until rising_edge(clk); rxd <= x"25";
        wait until rising_edge(clk); rxd <= x"01"; wait until rising_edge(clk); rxv <= '0';
        wait for 100 ns;
        chk("host C1 25 01: tape byte A5", trd = x"A5");
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
