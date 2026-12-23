-- SPDX-License-Identifier: GPL-3.0-or-later
-- CE150_cmt: the demodulator against the real LH5810_core as the tape recorder output (F = 63H, G = 17H,
-- the values of the ROM), the encoder against a second demodulator, and the relays.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ce150_cmt is end entity;

architecture sim of tb_ce150_cmt is
    signal clk, pos, reset : std_logic := '0';
    -- the LH5810 that plays the PC-1500
    signal rs : std_logic_vector(3 downto 0) := x"0";
    signal d_i, d_o : std_logic_vector(7 downto 0) := x"00";
    signal rw, cs : std_logic := '1';
    signal sd0 : std_logic;
    signal pa_o, pa_oe, pb_o, pb_oe, pcx : std_logic_vector(7 downto 0);
    -- DUT A: demodulates the LH5810, plays bytes. DUT B: demodulates what A plays
    signal pa_a : std_logic_vector(7 downto 0) := x"21";
    signal a_in : std_logic;
    signal a_txd, b_txd, rx_d : std_logic_vector(7 downto 0);
    signal a_txv, b_txv, rx_v : std_logic := '0';
    signal a_relay, b_relay : std_logic_vector(1 downto 0);
    signal a_fill, b_fill : unsigned(4 downto 0);
    type bytes_t is array (0 to 15) of std_logic_vector(7 downto 0);
    signal ga, gb : bytes_t;
    signal na, nb : natural := 0;
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 25 ns;            -- 20 MHz
    pos <= not pos after 385 ns;           -- 1.3 MHz

    lh : entity work.LH5810_core
        port map (PHI_OS => pos, RESET => reset, PA_I => x"FF", PA_O => pa_o, PA_OE => pa_oe,
                  PB_I => x"FF", PB_O => pb_o, PB_OE => pb_oe, PC => pcx,
                  P_PHI => '0', CS0 => cs, CS1 => cs, nCS2 => '0', RS => rs, D_I => d_i, D_O => d_o, D_OE => open,
                  RW => rw, ME0 => '0', ME1 => '1', DME0 => open, DME1 => open, W0 => '0', W1 => '0', WAIT_OUT => open,
                  INT_OUT => open, IRQ => '0', CL0_I => '0', CL0_O => open, CL0_OE => open, SD0 => sd0,
                  CL1 => '0', SD1 => '1', LC => '0');

    a : entity work.CE150_cmt
        generic map (LEAD_POS => 20000)
        port map (clk => clk, RESET => reset, PHI_OS => pos, CMT_OUT => sd0, CMT_IN => a_in, PA => pa_a,
                  TXB_DATA => a_txd, TXB_VALID => a_txv, RXB_DATA => rx_d, RXB_VALID => rx_v,
                  RELAY => a_relay, FILL => a_fill);
    b : entity work.CE150_cmt
        port map (clk => clk, RESET => reset, PHI_OS => pos, CMT_OUT => a_in, CMT_IN => open, PA => x"21",
                  TXB_DATA => b_txd, TXB_VALID => b_txv, RXB_DATA => x"00", RXB_VALID => '0',
                  RELAY => b_relay, FILL => b_fill);

    process (clk) begin
        if rising_edge(clk) then
            if a_txv = '1' then ga(na) <= a_txd; na <= na + 1; end if;
            if b_txv = '1' then gb(nb) <= b_txd; nb <= nb + 1; end if;
        end if;
    end process;

    process
        constant DATA : bytes_t := (x"55", x"A3", x"00", x"FF", x"3C", x"81", x"7E", x"C4", others => x"00");
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
        procedure wr(r : std_logic_vector(3 downto 0); v : std_logic_vector(7 downto 0)) is
        begin
            rs <= r; d_i <= v; rw <= '0'; cs <= '1'; wait for 3 us; rw <= '1'; cs <= '0'; wait for 1 us;
        end procedure;
    begin
        reset <= '1'; wait for 5 us; reset <= '0'; wait for 5 us;
        -- relays
        pa_a <= x"23"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        chk("PA1 pulse: remote 0 on", a_relay = "01");
        pa_a <= x"25"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        chk("PA2 pulse: remote 0 off", a_relay = "00");
        pa_a <= x"29"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        chk("PA3 pulse: remote 1 on", a_relay = "10");
        pa_a <= x"31"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        chk("PA4 pulse: remote 1 off", a_relay = "00");

        -- demodulator against the LH5810
        wr(x"7", x"63");                       -- F: FX = divider bit 8, FY = bit 9, modulated
        wr(x"9", x"17");                       -- G: internal clock, divide by 4096
        wait for 2 ms;
        for i in 0 to 7 loop
            wr(x"6", DATA(i));
            wait for 38 ms;
        end loop;
        wait for 5 ms;
        chk("demodulator: 8 bytes", na = 8);
        chk("demodulator: bytes", ga(0 to 7) = DATA(0 to 7));

        -- encoder, through the second demodulator
        pa_a <= x"23"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        for i in 0 to 5 loop
            wait until rising_edge(clk); rx_d <= DATA(i); rx_v <= '1'; wait until rising_edge(clk); rx_v <= '0'; wait for 100 ns;
        end loop;
        chk("play queue holds 6 bytes", a_fill = 6);
        wait for 15 ms + 6 * 36 ms;
        chk("encoder to demodulator: 6 bytes", nb = 6);
        chk("encoder to demodulator: bytes", gb(0 to 5) = DATA(0 to 5));
        chk("play queue is empty", a_fill = 0);
        pa_a <= x"25"; wait for 1 us; pa_a <= x"21"; wait for 1 us;
        chk("relay off: CMT IN is 1", a_in = '1');
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
