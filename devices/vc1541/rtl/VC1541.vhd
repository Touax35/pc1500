-- SPDX-License-Identifier: GPL-3.0-or-later
-- VC1541: two Commodore VC 1541 drives at command level, with D64 images on one SD card.
-- vc_iec is the serial bus, vc_seq with ucode/dos.uc the disk commands, vc_sd the card.
--
-- Bus lines: *_i is the level of the line ('1' = released), *_pull = '1' pulls it low.
-- Ports of the sequencer:
--   IN  0 state of vc_iec      1 received byte      2 card: 0 busy, 1 error
--       3 bit 0: a new image choice waits           4, 5 image of drive 0 and 1 from the test port
--   OUT 0 control of vc_iec    1 byte to send       2 last byte to send
--       3 card: 1 read, 2 write                     4, 5, 6 card block, low byte first
--       7 bit 0: selected drive, bit 1: UI- speed   8 lamps: 1:0 active, 3:2 error, 4 unsupported command
--       9 the new image choice was used
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity VC1541 is
    generic (
        CLK_HZ : positive := 27000000;
        SPEED  : positive := 1;                          -- divides the bus times (simulation only)
        MS_CLK : positive := 27000                       -- clocks per ms of the card time limits
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        atn_i     : in  std_logic;
        clk_i     : in  std_logic;
        data_i    : in  std_logic;
        reset_i   : in  std_logic;
        clk_pull  : out std_logic;
        data_pull : out std_logic;
        sd_clk    : out std_logic;
        sd_cs_n   : out std_logic;
        sd_mosi   : out std_logic;
        sd_miso   : in  std_logic;
        img0      : in  std_logic_vector(7 downto 0) := x"FF";
        img1      : in  std_logic_vector(7 downto 0) := x"FF";
        img_we    : in  std_logic := '0';                -- one clk: use img0 and img1 from now on
        lamps     : out std_logic_vector(4 downto 0)
    );
end entity;

architecture rtl of VC1541 is
    signal rs      : std_logic_vector(2 downto 0) := "000";
    signal r       : std_logic := '1';
    signal ma      : std_logic_vector(12 downto 0);
    signal md, mq, ram_q, buf_q, io_d, io_q, rx : std_logic_vector(7 downto 0);
    signal mwe, io_we, ram_we, buf_we, sel_buf : std_logic;
    signal io_a    : std_logic_vector(3 downto 0);
    signal st      : std_logic_vector(6 downto 0);
    signal busy, sd_err, sd_rd, sd_wr, ctl_we, tx_we, chg : std_logic := '0';
    signal lba     : std_logic_vector(17 downto 0) := (others => '0');
    signal drv, fast : std_logic := '0';
    signal lamp_r  : std_logic_vector(4 downto 0) := (others => '0');
    type ram_t is array (0 to 4095) of std_logic_vector(7 downto 0);
    signal ram     : ram_t := (others => x"00");
begin
    process (clk) begin
        if rising_edge(clk) then
            rs <= rs(1 downto 0) & reset_i;
            r  <= rst or not (rs(2) or rs(1));           -- two clocks low: not a spike
        end if;
    end process;

    seq : entity work.vc_seq
        port map (clk => clk, rst => r, drv => drv, ma => ma, md => md, mwe => mwe, mq => mq,
                  io_a => io_a, io_d => io_d, io_we => io_we, io_q => io_q, dbg => open, dbg_v => open);

    ram_we <= mwe and not ma(12);
    buf_we <= mwe and ma(12);
    process (clk) begin
        if rising_edge(clk) then
            if ram_we = '1' then ram(to_integer(unsigned(ma(11 downto 0)))) <= md; end if;
            ram_q   <= ram(to_integer(unsigned(ma(11 downto 0))));
            sel_buf <= ma(12);
        end if;
    end process;
    mq <= buf_q when sel_buf = '1' else ram_q;

    with io_a select io_q <=
        '0' & st                    when x"0",
        rx                          when x"1",
        "000000" & sd_err & busy    when x"2",
        "0000000" & chg             when x"3",
        img0                        when x"4",
        img1                        when x"5",
        x"00"                       when others;

    ctl_we <= '1' when io_we = '1' and io_a = x"0" else '0';
    tx_we  <= '1' when io_we = '1' and (io_a = x"1" or io_a = x"2") else '0';
    sd_rd  <= '1' when io_we = '1' and io_a = x"3" and io_d(0) = '1' else '0';
    sd_wr  <= '1' when io_we = '1' and io_a = x"3" and io_d(1) = '1' else '0';
    process (clk) begin
        if rising_edge(clk) then
            if io_we = '1' then
                case io_a is
                    when x"4" => lba(7 downto 0)   <= io_d;
                    when x"5" => lba(15 downto 8)  <= io_d;
                    when x"6" => lba(17 downto 16) <= io_d(1 downto 0);
                    when x"7" => drv <= io_d(0); fast <= io_d(1);
                    when x"8" => lamp_r <= io_d(4 downto 0);
                    when x"9" => chg <= '0';
                    when others => null;
                end case;
            end if;
            if img_we = '1' then chg <= '1'; end if;
            if r = '1' then drv <= '0'; fast <= '0'; lamp_r <= (others => '0'); end if;
            if rst = '1' then chg <= '0'; end if;
        end if;
    end process;
    lamps <= lamp_r;

    bus_u : entity work.vc_iec
        generic map (CLK_HZ => CLK_HZ, SPEED => SPEED)
        port map (clk => clk, rst => r, atn_i => atn_i, clk_i => clk_i, data_i => data_i,
                  clk_pull => clk_pull, data_pull => data_pull, fast => fast,
                  ctl => io_d(3 downto 0), ctl_we => ctl_we, rx_data => rx,
                  tx_data => io_d, tx_eoi => io_a(1), tx_we => tx_we, st => st);

    -- A bus reset does not stop a block write of the card: rst, not r.
    card : entity work.vc_sd
        generic map (CLK_HZ => CLK_HZ, MS_CLK => MS_CLK)
        port map (clk => clk, rst => rst, rd => sd_rd, wr => sd_wr, lba => lba, busy => busy, err => sd_err,
                  buf_a => ma(8 downto 0), buf_d => md, buf_we => buf_we, buf_q => buf_q,
                  sd_clk => sd_clk, sd_cs_n => sd_cs_n, sd_mosi => sd_mosi, sd_miso => sd_miso);
end architecture;
