-- SPDX-License-Identifier: GPL-3.0-or-later
-- iec_host: a controller of the Commodore serial bus. It takes the place of the computer for tests:
-- the test port of the board (vc_port.vhd) and the testbenches use it.
--
-- It takes operations with a byte of data:
--   1  send the byte under ATN (pulls ATN first, if it is not low)
--   2  send the byte as data (releases ATN first)
--   3  as 2, with the signal for the last byte
--   4  release all lines
--   5  receive: turnaround if ATN is low, then bytes until the last byte, or until d bytes if d > 0
--   6  pull RESET low for d x 256 microseconds
--   7  wait d x 256 microseconds
-- err: 0 none, 1 no device answers, 3 a byte was not confirmed, 4 the drive has nothing to send.
-- An error releases all lines and stops. go = '1' clears the error and the last byte flag.
-- SPEED divides all times. Use it only in a simulation.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity iec_host is
    generic (
        CLK_HZ : positive := 27000000;
        SPEED  : positive := 1;
        BIT_US : positive := 60                          -- each half of a sent bit
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        go         : in  std_logic;
        op         : in  std_logic_vector(2 downto 0);
        op_d       : in  std_logic_vector(7 downto 0);
        op_valid   : in  std_logic;
        op_ready   : out std_logic;                      -- one clk: the operation is done
        rx_data    : out std_logic_vector(7 downto 0);
        rx_valid   : out std_logic;                      -- one clk
        rx_room    : in  std_logic;                      -- '0' stops the drive between two bytes
        err        : out std_logic_vector(2 downto 0);
        last       : out std_logic;                      -- the drive signalled the last byte
        clk_i      : in  std_logic;
        data_i     : in  std_logic;
        atn_pull   : out std_logic;
        clk_pull   : out std_logic;
        data_pull  : out std_logic;
        reset_pull : out std_logic
    );
end entity;

architecture rtl of iec_host is
    constant US : positive := CLK_HZ / 1000000 / SPEED;
    type state_t is (IDLE, A_ON, A_OFF, S_GAP, S_RDY, S_EOI1, S_EOI2, S_PRE, S_SET, S_VALID, S_ACK,
                     R_TURN, R_TURN2, R_WAIT, R_ARM, R_EOI, R_HI, R_LO, R_HOLD, PAUSE, FIN, FAIL);
    signal s       : state_t := IDLE;
    signal c, d    : std_logic_vector(1 downto 0) := "11";
    signal ck, dt  : std_logic;
    signal atn_p, talk_p, listen_p : std_logic := '0';   -- ATN low, CLK held low, DATA held low
    signal pre     : natural range 0 to US - 1 := 0;
    signal t       : unsigned(15 downto 0) := (others => '0');
    signal n       : unsigned(2 downto 0) := (others => '0');
    signal cnt     : unsigned(7 downto 0) := (others => '0');
    signal sh      : std_logic_vector(7 downto 0) := (others => '0');
    signal e       : std_logic_vector(2 downto 0) := "000";
    signal eoi     : std_logic := '0';
begin
    ck <= c(1); dt <= d(1);
    err <= e; last <= eoi; rx_data <= sh;
    op_ready <= '1' when s = FIN else '0';

    process (clk)
        variable nx : state_t;
    begin
        if rising_edge(clk) then
            c <= c(0) & clk_i; d <= d(0) & data_i;
            rx_valid <= '0';
            nx := s;
            if pre = US - 1 then pre <= 0; t <= t + 1; else pre <= pre + 1; end if;

            case s is
                when IDLE =>
                    n <= "000"; cnt <= (others => '0');
                    if op_valid = '1' and e = "000" then
                        sh <= op_d;
                        case op is
                            when "001" => if atn_p = '1' then nx := S_GAP; else nx := A_ON; end if;
                            when "010" | "011" => if atn_p = '1' then nx := A_OFF; else nx := S_GAP; end if;
                            when "101" => if atn_p = '1' then nx := R_TURN; else nx := R_WAIT; end if;
                            when "110" | "111" => nx := PAUSE;
                            when others => atn_p <= '0'; talk_p <= '0'; listen_p <= '0'; nx := FIN;
                        end case;
                    end if;
                -- ATN low: a drive must pull DATA low in 1000 microseconds
                when A_ON =>
                    atn_p <= '1'; talk_p <= '1'; listen_p <= '0';
                    if t = 1000 then
                        if dt = '0' then nx := S_GAP; else e <= "001"; nx := FAIL; end if;
                    end if;
                when A_OFF => if t = 21 then atn_p <= '0'; nx := S_GAP; end if;
                -- send
                when S_GAP =>
                    if t = 101 then
                        if dt = '1' then e <= "001"; nx := FAIL; else nx := S_RDY; end if;
                    end if;
                when S_RDY =>
                    if dt = '1' then
                        if op = "011" then nx := S_EOI1; else nx := S_PRE; end if;
                    end if;
                when S_EOI1 => if dt = '0' then nx := S_EOI2; end if;
                when S_EOI2 => if dt = '1' then nx := S_PRE; end if;
                when S_PRE  => if t = 41 then nx := S_SET; end if;
                when S_SET  => if t = BIT_US then nx := S_VALID; end if;
                when S_VALID =>
                    if t = BIT_US then
                        sh <= '0' & sh(7 downto 1); n <= n + 1;
                        if n = 7 then nx := S_ACK; else nx := S_SET; end if;
                    end if;
                when S_ACK =>
                    if t >= 4 and dt = '0' then nx := FIN;
                    elsif t = 1000 then e <= "011"; nx := FAIL; end if;
                -- turnaround: DATA low, then ATN and CLK released, then the drive pulls CLK low
                when R_TURN  => if t = 21 then listen_p <= '1'; atn_p <= '0'; talk_p <= '0'; nx := R_TURN2; end if;
                when R_TURN2 =>
                    if t >= 4 and ck = '0' then nx := R_WAIT;
                    elsif t = 65000 then e <= "001"; nx := FAIL; end if;
                -- receive
                when R_WAIT => n <= "000"; if ck = '1' and rx_room = '1' then nx := R_ARM; end if;
                when R_ARM  =>
                    if ck = '0' then nx := R_HI;
                    elsif t = 256 and eoi = '0' then nx := R_EOI;
                    elsif t = 512 then e <= "100"; nx := FAIL; end if;
                when R_EOI  => eoi <= '1'; if t = 81 then nx := R_ARM; end if;
                when R_HI   => if ck = '1' then sh <= dt & sh(7 downto 1); nx := R_LO; end if;
                when R_LO   =>
                    if ck = '0' then
                        n <= n + 1; nx := R_HI;
                        if n = 7 then
                            rx_valid <= '1'; cnt <= cnt + 1;
                            if eoi = '1' or (op_d /= x"00" and cnt + 1 = unsigned(op_d)) then nx := R_HOLD; else nx := R_WAIT; end if;
                        end if;
                    end if;
                -- the drive must see the confirmation before ATN goes low. A computer needs this time anyway
                when R_HOLD => if t = 101 then nx := FIN; end if;
                when PAUSE => if t = unsigned(op_d) & x"00" then nx := FIN; end if;
                when FIN  => nx := IDLE;
                when FAIL => atn_p <= '0'; talk_p <= '0'; listen_p <= '0'; nx := IDLE;
            end case;

            if go = '1' then e <= "000"; eoi <= '0'; end if;
            if nx /= s then pre <= 0; t <= (others => '0'); end if;
            s <= nx;
            if rst = '1' then
                s <= IDLE; atn_p <= '0'; talk_p <= '0'; listen_p <= '0'; e <= "000"; eoi <= '0';
            end if;
        end if;
    end process;

    atn_pull   <= atn_p;
    clk_pull   <= '1' when s = S_SET or s = S_ACK or (talk_p = '1' and s /= S_RDY and s /= S_EOI1 and s /= S_EOI2
                                                      and s /= S_PRE and s /= S_VALID) else '0';
    data_pull  <= '1' when ((s = S_SET or s = S_VALID) and sh(0) = '0') or (listen_p = '1' and s /= R_ARM and s /= R_HI and s /= R_LO) else '0';
    reset_pull <= '1' when s = PAUSE and op = "110" else '0';
end architecture;
