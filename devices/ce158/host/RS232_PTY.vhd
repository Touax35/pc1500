-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : RS232_PTY / sim
-- File                : devices/ce158/host/RS232_PTY.vhd
-- Purpose             : SIMULATION MODEL (not RTL). The far end of the CE-158 RS-232
--                       cable, joined to a pseudo-terminal of the host by
--                       devices/pc1500/sdl/ce158_pty.c (GHDL VHPIDIRECT).
--
-- It works on the logic side of the CE-158 RTL (devices/ce158/rtl/CE158.vhd):
--   * CE-158 -> host: a receiver on TXD. The CE-158 sends a character; this
--     model decodes it and writes it to the pseudo-terminal.
--   * host -> CE-158: a transmitter on RXD. A character that the host program
--     writes to the pseudo-terminal is sent to the CE-158.
-- Both run on UARTCLK, the HD14569B output of the CE-158 (16 clocks per bit, as
-- in the CDP1854A), and take the framing (word length, parity, stop bits) from
-- the UART control register CR. So the cable always has the baud rate and the
-- format that the PC-1500 program chose (SETCOM), with no set-up on the host.
-- The receiver checks the start bit 8 clocks after its falling edge, then takes
-- each bit 16 clocks apart (as the CDP1854A).
--
-- Host characters wait in a FIFO until the CE-158 has written its control
-- register (CR /= 00), then go out one after the other with GAP_BITS of mark
-- between them. Nothing slows the host down: there is no flow control on the
-- real cable either (lhconf/doc/ce158.md).
-- CTS, DSR and DCD are on when MODEM_ON, as the cable of lhconf does (host RTS
-- -> CTS, host DTR -> DSR and CD). DTR and RTS of the CE-158 are reported.
--
-- Link with devices/pc1500/sdl/ce158_pty.c (tools/pc1500_sdl.sh with CE158=1).
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- The C functions of ce158_pty.c (GHDL VHPIDIRECT)
package ce158_pty_pkg is
    -- Open the pseudo-terminal and print its name. 0 = open, -1 = failed.
    function ce158_pty_open return integer;
    attribute foreign of ce158_pty_open : function is "VHPIDIRECT ce158_pty_open";
    -- A character from the host program, or -1.
    function ce158_pty_getc return integer;
    attribute foreign of ce158_pty_getc : function is "VHPIDIRECT ce158_pty_getc";
    -- Send a character to the host program. 0 = sent, -1 = lost.
    function ce158_pty_putc (c : integer) return integer;
    attribute foreign of ce158_pty_putc : function is "VHPIDIRECT ce158_pty_putc";
end package ce158_pty_pkg;

package body ce158_pty_pkg is
    function ce158_pty_open return integer is
    begin
        assert false report "ce158_pty_open: VHPIDIRECT, link ce158_pty.c" severity failure;
        return -1;
    end function;
    function ce158_pty_getc return integer is
    begin
        assert false report "ce158_pty_getc: VHPIDIRECT, link ce158_pty.c" severity failure;
        return -1;
    end function;
    function ce158_pty_putc (c : integer) return integer is
    begin
        assert false report "ce158_pty_putc: VHPIDIRECT, link ce158_pty.c" severity failure;
        return -1;
    end function;
end package body ce158_pty_pkg;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.ce158_pty_pkg.all;

entity RS232_PTY is
    generic (
        POLL     : time    := 100 us;     -- the host is read at least this often (simulated time)
        GAP_BITS : natural := 1;          -- mark between two host characters, in bits
        MODEM_ON : boolean := true        -- CTS, DSR and DCD on
    );
    port (
        TXD     : in  std_logic;          -- from the CE-158, '1' = mark
        RXD     : out std_logic;          -- to the CE-158, '1' = mark
        DTR     : in  std_logic;          -- from the CE-158, '1' = on
        RTS     : in  std_logic;
        CTS     : out std_logic;          -- to the CE-158, '1' = on
        DSR     : out std_logic;
        DCD     : out std_logic;
        UARTCLK : in  std_logic;          -- CE-158 MON_UARTCLK, 16 x baud
        CR      : in  std_logic_vector(7 downto 0)   -- CE-158 MON_UART_CR
    );
end entity RS232_PTY;

architecture sim of RS232_PTY is
begin
    CTS <= '1' when MODEM_ON else '0';
    DSR <= '1' when MODEM_ON else '0';
    DCD <= '1' when MODEM_ON else '0';

    modem : process (DTR, RTS)
    begin
        if now > 0 ns then
            report "RS232_PTY: CE-158 DTR " & std_logic'image(DTR) & ", RTS " & std_logic'image(RTS)
                   & " at " & time'image(now);
        end if;
    end process;

    main : process
        -- framing from the control register (CDP1854A Table 4)
        function word_len (c : std_logic_vector(7 downto 0)) return natural is
        begin
            return 5 + to_integer(unsigned(c(4 downto 3)));
        end function;
        function parity_bit (d : std_logic_vector(7 downto 0); n : natural; even : std_logic) return std_logic is
            variable p : std_logic := '0';
        begin
            for i in 0 to n - 1 loop p := p xor d(i); end loop;
            if even = '1' then return p; else return not p; end if;
        end function;

        type fifo_t is array (0 to 1023) of std_logic_vector(7 downto 0);
        variable fifo        : fifo_t;
        variable head, count : natural := 0;
        variable next_poll   : time := 0 ns;
        variable c, r        : integer;

        -- receiver (CE-158 -> host)
        type rx_t is (R_IDLE, R_START, R_BITS);
        variable rx       : rx_t := R_IDLE;
        variable rx_cnt   : natural := 0;
        variable rx_bit   : natural := 0;
        variable rx_n     : natural := 8;
        variable rx_sh    : std_logic_vector(9 downto 0);
        variable rx_byte  : std_logic_vector(7 downto 0);
        variable txd_was_mark : boolean := false;

        -- transmitter (host -> CE-158)
        variable tx_frame : std_logic_vector(0 to 15);     -- start, data, parity, stop, gap
        variable tx_len   : natural := 0;     -- bits in the frame, 0 = idle
        variable tx_bit   : natural := 0;
        variable tx_cnt   : natural := 0;
        variable wl       : natural;
        variable b        : std_logic_vector(7 downto 0);
    begin
        RXD <= '1';
        if ce158_pty_open /= 0 then
            report "RS232_PTY: no pseudo-terminal; the RS-232 line stays idle" severity warning;
            wait;
        end if;
        loop
            wait until falling_edge(UARTCLK) for POLL;

            -- read the host
            if now >= next_poll then
                next_poll := now + POLL;
                loop
                    exit when count = fifo'length;
                    c := ce158_pty_getc;
                    exit when c < 0;
                    fifo((head + count) mod fifo'length) := std_logic_vector(to_unsigned(c, 8));
                    count := count + 1;
                end loop;
            end if;

            if UARTCLK'event and UARTCLK = '0' then
                ---------------------------------------------------------- receiver
                case rx is
                    when R_IDLE =>                 -- a start bit after a mark (not a break)
                        if TXD = '0' and txd_was_mark then rx := R_START; rx_cnt := 1; end if;
                    when R_START =>
                        rx_cnt := rx_cnt + 1;
                        if rx_cnt = 8 then
                            if TXD = '0' then
                                rx := R_BITS;  rx_cnt := 0;  rx_bit := 0;
                                rx_n := word_len(CR);
                                if CR(0) = '0' then rx_n := rx_n + 1; end if;   -- parity bit
                            else
                                rx := R_IDLE;                                     -- false start
                            end if;
                        end if;
                    when R_BITS =>
                        rx_cnt := rx_cnt + 1;
                        if rx_cnt = 16 then
                            rx_cnt := 0;
                            if rx_bit < rx_n then
                                rx_sh(rx_bit) := TXD;
                                rx_bit := rx_bit + 1;
                            else                                                  -- stop bit
                                wl := word_len(CR);
                                rx_byte := (others => '0');
                                for i in 0 to 7 loop
                                    if i < wl then rx_byte(i) := rx_sh(i); end if;
                                end loop;
                                if TXD /= '1' then
                                    report "RS232_PTY: framing error from the CE-158, character "
                                           & to_hstring(rx_byte) severity warning;
                                end if;
                                r := ce158_pty_putc(to_integer(unsigned(rx_byte)));
                                rx := R_IDLE;
                            end if;
                        end if;
                end case;

                txd_was_mark := TXD = '1';                  -- level at this clock, for the next

                ---------------------------------------------------------- transmitter
                if tx_len = 0 then
                    if count > 0 and CR /= x"00" then
                        b := fifo(head);
                        head := (head + 1) mod fifo'length;
                        count := count - 1;
                        wl := word_len(CR);
                        tx_frame := (others => '1');
                        tx_frame(0) := '0';                          -- start bit
                        for i in 0 to 7 loop
                            if i < wl then tx_frame(1 + i) := b(i); end if;
                        end loop;
                        tx_len := 1 + wl;
                        if CR(0) = '0' then
                            tx_frame(tx_len) := parity_bit(b, wl, CR(1));
                            tx_len := tx_len + 1;
                        end if;
                        -- stop bits (two when SBS) and the gap, all mark
                        tx_len := tx_len + 1 + GAP_BITS;
                        if CR(2) = '1' then tx_len := tx_len + 1; end if;
                        tx_bit := 0;  tx_cnt := 0;
                        RXD <= '0';
                    end if;
                else
                    tx_cnt := tx_cnt + 1;
                    if tx_cnt = 16 then
                        tx_cnt := 0;
                        tx_bit := tx_bit + 1;
                        if tx_bit = tx_len then
                            tx_len := 0;
                            RXD <= '1';
                        else
                            RXD <= tx_frame(tx_bit);
                        end if;
                    end if;
                end if;
            end if;
        end loop;
    end process;
end architecture sim;
