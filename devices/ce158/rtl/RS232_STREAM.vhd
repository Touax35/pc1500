-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : RS232_STREAM / rtl
-- File                : devices/ce158/rtl/RS232_STREAM.vhd
-- Purpose             : The far end of the CE-158 RS-232 cable, as a byte stream.
--                       Synthesisable version of devices/ce158/host/RS232_PTY.vhd.
-- Testbench           : devices/ce158/tb/tb_ce158_stream.vhd (tools/ce158_stream.sh)
--
-- It works on the logic side of CE158.vhd:
--   * CE-158 -> host: a receiver on TXD. Each character gives one clk of C2H_VALID.
--     There is no ready input: a serial line cannot wait. The consumer must have
--     room, or the character is lost.
--   * host -> CE-158: a transmitter on RXD. It takes a byte when H2C_VALID and
--     H2C_READY are both '1'. H2C_READY is '1' for one clk per character, so the
--     producer runs at the speed of the line.
-- Both run on UARTCLK (the HD14569B output, 16 x baud) and take the word length,
-- the parity and the stop bits from the UART control register CR. So the line has
-- the baud rate and the format of SETCOM, with no set-up on the host.
-- The transmitter waits until the CE-158 has written its control register
-- (CR /= 00). GAP_BITS of mark follow each character.
-- The parity bit of a received character is not checked: the CE-158 sends it, and
-- there is no noise on this line.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity RS232_STREAM is
    generic (
        GAP_BITS  : natural range 0 to 3 := 1
    );
    port (
        clk       : in  std_logic;
        RESET     : in  std_logic;
        UARTCLK   : in  std_logic;                      -- CE158 MON_UARTCLK, synchronous to clk
        CR        : in  std_logic_vector(7 downto 0);   -- CE158 MON_UART_CR
        TXD       : in  std_logic;                      -- from the CE-158, '1' = mark
        RXD       : out std_logic;                      -- to the CE-158, '1' = mark
        C2H_DATA  : out std_logic_vector(7 downto 0);
        C2H_VALID : out std_logic;
        H2C_DATA  : in  std_logic_vector(7 downto 0);
        H2C_VALID : in  std_logic;
        H2C_READY : out std_logic
    );
end entity RS232_STREAM;

architecture rtl of RS232_STREAM is
    signal uclk_d   : std_logic := '0';
    signal tick     : std_logic;                        -- falling edge of UARTCLK

    -- receiver
    type rx_t is (R_IDLE, R_START, R_BITS);
    signal rx       : rx_t := R_IDLE;
    signal rx_cnt   : unsigned(3 downto 0) := (others => '0');
    signal rx_bit   : natural range 0 to 9 := 0;
    signal rx_sh    : std_logic_vector(7 downto 0) := (others => '0');
    signal was_mark : std_logic := '0';
    signal c2h_v    : std_logic := '0';
    signal c2h_d    : std_logic_vector(7 downto 0) := (others => '0');

    -- transmitter: start, 8 data, parity (all shifted out LSB first, then mark)
    signal tx_sh    : std_logic_vector(9 downto 0) := (others => '1');
    signal tx_left  : natural range 0 to 15 := 0;       -- bits to go, 0 = idle
    signal tx_cnt   : unsigned(3 downto 0) := (others => '0');
    signal take     : std_logic;

    function word_len (c : std_logic_vector(7 downto 0)) return natural is
    begin
        return 5 + to_integer(unsigned(c(4 downto 3)));
    end function;
begin
    tick <= uclk_d and not UARTCLK;
    take <= '1' when tick = '1' and tx_left = 0 and H2C_VALID = '1' and CR /= x"00" and RESET = '0' else '0';
    H2C_READY <= take;
    RXD       <= tx_sh(0);
    C2H_DATA  <= c2h_d;
    C2H_VALID <= c2h_v;

    main : process (clk)
        variable wl, n : natural range 0 to 15;
        variable p     : std_logic;
        variable f     : std_logic_vector(9 downto 0);
    begin
        if rising_edge(clk) then
            uclk_d <= UARTCLK;
            c2h_v  <= '0';
            if RESET = '1' then
                rx <= R_IDLE;  was_mark <= '0';
                tx_sh <= (others => '1');  tx_left <= 0;
            elsif tick = '1' then
                wl := word_len(CR);
                -------------------------------------------------------- receiver
                case rx is
                    when R_IDLE =>                      -- a start bit after a mark (not a break)
                        rx_cnt <= to_unsigned(1, 4);
                        if TXD = '0' and was_mark = '1' then rx <= R_START; end if;
                    when R_START =>                     -- check the middle of the start bit
                        rx_cnt <= rx_cnt + 1;
                        if rx_cnt = 7 then
                            rx_cnt <= (others => '0');
                            rx_bit <= 0;
                            rx_sh  <= (others => '0');
                            if TXD = '0' then rx <= R_BITS; else rx <= R_IDLE; end if;
                        end if;
                    when R_BITS =>
                        rx_cnt <= rx_cnt + 1;
                        if rx_cnt = 15 then
                            n := wl;
                            if CR(0) = '0' then n := n + 1; end if;      -- parity bit
                            if rx_bit < wl then rx_sh(rx_bit) <= TXD; end if;
                            if rx_bit >= n then                           -- stop bit
                                c2h_d <= rx_sh;
                                c2h_v <= '1';
                                rx    <= R_IDLE;
                            else
                                rx_bit <= rx_bit + 1;
                            end if;
                        end if;
                end case;
                was_mark <= TXD;
                -------------------------------------------------------- transmitter
                if tx_left = 0 then
                    if take = '1' then
                        f := (others => '1');
                        f(0) := '0';
                        p := not CR(1);                                   -- EPE = 1: even
                        for i in 0 to 7 loop
                            if i < wl then
                                f(1 + i) := H2C_DATA(i);
                                p := p xor H2C_DATA(i);
                            end if;
                        end loop;
                        n := 1 + wl;
                        if CR(0) = '0' then f(n) := p; n := n + 1; end if;
                        n := n + 1 + GAP_BITS;
                        if CR(2) = '1' then n := n + 1; end if;           -- second stop bit
                        tx_sh   <= f;
                        tx_left <= n;
                        tx_cnt  <= (others => '0');
                    end if;
                else
                    tx_cnt <= tx_cnt + 1;
                    if tx_cnt = 15 then
                        tx_sh   <= '1' & tx_sh(9 downto 1);
                        tx_left <= tx_left - 1;
                    end if;
                end if;
            end if;
        end if;
    end process main;
end architecture rtl;
