-- SPDX-License-Identifier: GPL-3.0-or-later
-- Packs the plotter events of the CE-150 into packets on the aux byte stream of the bridge, and
-- takes the host packets. Format: doc/CE150_link.md.
--
-- FPGA to host, 3 bytes:
--   byte 0   1 c c p r r r r   bit 7 = 1 marks the start. c c = pen color (0 black, 1 blue,
--                              2 green, 3 red), p = pen down, r = 0 (reserved)
--   byte 1   0 x x x x x x x   dx, 7 bit two's complement: sum of the X steps (+1 right)
--   byte 2   0 y y y y y y y   dy, the same for Y steps (+1 paper feed)
-- The deltas draw with the pen state of byte 0. A packet leaves when a step is waiting and one of
-- these holds: FLUSH_CLKS clocks passed since the first step, a sum reached 60, or the pen state
-- changes. So the rate stays under 300 B/s at the default 10 ms.
-- If the stream does not take a byte, the sums go on (they saturate at +-63): steps can be lost.
--
-- Tape packets, also 3 bytes, byte 0 = 81 or 82 (the low nibble is not 0, so a plot reader skips them):
--   81 d d    a byte of the tape recorder output (CSAVE): byte 1 = bits 6:0, byte 2 = bit 7
--   82 r f    state: byte 1 = relay 1 and relay 0 (bit 1, bit 0), byte 2 = bytes waiting in the play queue
--             (0 to 16). Sent when one of them changes.
--
-- Host to FPGA (bit 7 = 1 starts a packet):
--   A0 / A1  paper feed key released / pressed
--   B0 / B1  battery good / low
--   C1 d d   a byte for the tape player (CLOAD): byte 1 = bits 6:0, byte 2 = bit 7
--   other    ignored
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity CE150_link is
    generic (FLUSH_CLKS : positive := 270000);       -- 10 ms at 27 MHz
    port (
        clk      : in  std_logic;
        RESET    : in  std_logic;
        X_STEP   : in  std_logic;
        X_DIR    : in  std_logic;
        Y_STEP   : in  std_logic;
        Y_DIR    : in  std_logic;
        PEN      : in  std_logic;
        COLOR    : in  std_logic_vector(1 downto 0);
        TX_DATA  : out std_logic_vector(7 downto 0);
        TX_VALID : out std_logic;
        TX_READY : in  std_logic;
        RX_DATA  : in  std_logic_vector(7 downto 0);
        RX_VALID : in  std_logic;
        RX_READY : out std_logic;
        FEED_KEY : out std_logic;
        PRINT_SW : out std_logic;
        LOWBAT   : out std_logic;
        -- tape
        TAPE_TX_DATA  : in  std_logic_vector(7 downto 0) := (others => '0');
        TAPE_TX_VALID : in  std_logic := '0';
        TAPE_RX_DATA  : out std_logic_vector(7 downto 0);
        TAPE_RX_VALID : out std_logic;
        RELAY    : in  std_logic_vector(1 downto 0) := "00";
        FILL     : in  unsigned(4 downto 0) := (others => '0')
    );
end entity;

architecture rtl of CE150_link is
    signal ax, ay     : signed(7 downto 0) := (others => '0');
    signal cur_pen    : std_logic := '0';
    signal cur_color  : std_logic_vector(1 downto 0) := "00";
    signal timer      : natural range 0 to FLUSH_CLKS := 0;
    signal pkt        : std_logic_vector(23 downto 0);
    signal idx        : natural range 0 to 3 := 0;      -- 0 = idle, 1..3 = byte being sent
    signal key_r, bat_r : std_logic := '0';
    signal prt_r      : std_logic := '1';
    signal tape_pkt   : std_logic_vector(23 downto 0);
    signal tape_pend, stat_pend : std_logic := '0';
    signal relay_q    : std_logic_vector(1 downto 0) := "00";
    signal fill_q     : unsigned(4 downto 0) := (others => '0');
    signal rx_n       : natural range 0 to 2 := 0;         -- payload bytes still to come
    signal rx_lo      : std_logic_vector(6 downto 0);
begin
    FEED_KEY <= key_r;
    PRINT_SW <= prt_r;
    LOWBAT   <= bat_r;
    RX_READY <= '1';

    TX_VALID <= '1' when idx /= 0 else '0';
    TX_DATA  <= pkt(23 downto 16) when idx = 1 else
                pkt(15 downto 8)  when idx = 2 else
                pkt(7 downto 0);

    process (clk)
        variable nx, ny : signed(7 downto 0);
        variable pend, flush : boolean;
        function sat (v : signed(7 downto 0)) return signed is
        begin
            if v > 63 then return to_signed(63, 8);
            elsif v < -64 then return to_signed(-64, 8);
            else return v; end if;
        end function;
    begin
        if rising_edge(clk) then
            -- host side
            TAPE_RX_VALID <= '0';
            if RX_VALID = '1' then
                if RX_DATA(7) = '1' then
                    rx_n <= 0;
                    case RX_DATA is
                        when x"A0" => key_r <= '0';
                        when x"A1" => key_r <= '1';
                        when x"A2" => prt_r <= '0';
                        when x"A3" => prt_r <= '1';
                        when x"B0" => bat_r <= '0';
                        when x"B1" => bat_r <= '1';
                        when x"C1" => rx_n <= 2;
                        when others => null;
                    end case;
                elsif rx_n = 2 then
                    rx_lo <= RX_DATA(6 downto 0); rx_n <= 1;
                elsif rx_n = 1 then
                    TAPE_RX_DATA <= RX_DATA(0) & rx_lo; TAPE_RX_VALID <= '1'; rx_n <= 0;
                end if;
            end if;

            -- tape events wait for the sender
            if TAPE_TX_VALID = '1' then
                tape_pkt <= x"81" & '0' & TAPE_TX_DATA(6 downto 0) & "0000000" & TAPE_TX_DATA(7);
                tape_pend <= '1';
            end if;
            relay_q <= RELAY; fill_q <= FILL;
            if RELAY /= relay_q or FILL /= fill_q then stat_pend <= '1'; end if;

            -- sums with this clock's step
            nx := ax; ny := ay;
            if X_STEP = '1' then
                if X_DIR = '1' then nx := sat(ax + 1); else nx := sat(ax - 1); end if;
            end if;
            if Y_STEP = '1' then
                if Y_DIR = '1' then ny := sat(ay + 1); else ny := sat(ay - 1); end if;
            end if;
            pend := (nx /= 0) or (ny /= 0);

            if RESET = '1' then
                ax <= (others => '0'); ay <= (others => '0'); idx <= 0; timer <= 0;
                cur_pen <= '0'; cur_color <= "00"; key_r <= '0'; bat_r <= '0';
            else
                ax <= nx; ay <= ny;
                if pend and timer < FLUSH_CLKS then timer <= timer + 1; end if;
                if not pend then timer <= 0; end if;

                if idx /= 0 then
                    if TX_READY = '1' then
                        if idx = 3 then idx <= 0; else idx <= idx + 1; end if;
                    end if;
                elsif tape_pend = '1' then
                    pkt <= tape_pkt; idx <= 1; tape_pend <= '0';
                elsif stat_pend = '1' then
                    pkt <= x"82" & "000000" & RELAY & "000" & std_logic_vector(FILL);
                    idx <= 1; stat_pend <= '0';
                else
                    flush := pend and (timer = FLUSH_CLKS or abs(nx) >= 60 or abs(ny) >= 60
                                       or PEN /= cur_pen or COLOR /= cur_color);
                    if flush then
                        pkt <= '1' & cur_color & cur_pen & "0000"
                               & '0' & std_logic_vector(nx(6 downto 0))
                               & '0' & std_logic_vector(ny(6 downto 0));
                        idx <= 1; ax <= (others => '0'); ay <= (others => '0'); timer <= 0;
                        cur_pen <= PEN; cur_color <= COLOR;
                    elsif not pend then
                        cur_pen <= PEN; cur_color <= COLOR;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture;
