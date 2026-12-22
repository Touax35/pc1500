-- SPDX-License-Identifier: GPL-3.0-or-later
-- vc_sd: reads and writes blocks of 512 bytes of an SD card in SPI mode, through one buffer.
--
-- rd or wr = '1' for one clk starts a transfer of block lba. busy is '1' until its end, then err tells
-- if it failed. The card starts by itself at the first transfer, and again after each error, so a card
-- can be changed. SDSC, SDHC and SDXC cards work. All commands and data have a CRC, both ways.
-- The buffer belongs to the user when busy = '0'. buf_q is valid one clk after buf_a.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vc_sd is
    generic (
        CLK_HZ : positive := 27000000;
        MS_CLK : positive := 27000                       -- clocks per ms of the time limits (less in a simulation)
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        rd, wr  : in  std_logic;
        lba     : in  std_logic_vector(17 downto 0);
        busy    : out std_logic;
        err     : out std_logic;
        buf_a   : in  std_logic_vector(8 downto 0);
        buf_d   : in  std_logic_vector(7 downto 0);
        buf_we  : in  std_logic;
        buf_q   : out std_logic_vector(7 downto 0);
        sd_clk  : out std_logic;
        sd_cs_n : out std_logic;
        sd_mosi : out std_logic;
        sd_miso : in  std_logic
    );
end entity;

architecture rtl of vc_sd is
    constant SLOW : positive := (CLK_HZ + 799999) / 800000;   -- clk per half SPI clock: at most 400 kHz
    type state_t is (IDLE, POWER, CMD, R1, EXTRA, EVAL, RTOK, RDATA, RCRC, WTOK, WDATA, WCRC, WRESP, WBUSY, TAIL);
    signal s      : state_t := IDLE;
    type step_t is (CMD0, CMD8, CMD59, CMD55, CMD41, CMD58, CMD16, CMD17, CMD24);
    signal step   : step_t := CMD0;
    signal ready, hc, v1, do_wr, bad, fast : std_logic := '0';
    -- byte engine
    signal bgo, brun, sck : std_logic := '0';
    signal bdone, bdone1 : std_logic := '0';           -- bdone1: one clk for the buffer output (mq)
    signal tx, rx : std_logic_vector(7 downto 0) := x"FF";
    signal bitn   : unsigned(2 downto 0) := "000";
    signal div    : natural range 0 to SLOW - 1 := 0;
    signal crc7   : std_logic_vector(6 downto 0) := (others => '0');
    signal crc16  : std_logic_vector(15 downto 0) := (others => '0');
    signal cs     : std_logic := '0';
    signal n      : unsigned(9 downto 0) := (others => '0');
    signal r      : std_logic_vector(7 downto 0) := x"FF";
    signal ms     : natural range 0 to MS_CLK - 1 := 0;
    signal tmo    : unsigned(9 downto 0) := (others => '0');
    signal arg    : std_logic_vector(31 downto 0);
    signal code   : std_logic_vector(5 downto 0);
    type mem_t is array (0 to 511) of std_logic_vector(7 downto 0);
    signal mem    : mem_t := (others => x"00");
    signal ma     : std_logic_vector(8 downto 0);
    signal md, mq : std_logic_vector(7 downto 0) := x"00";
    signal mwe, iwe : std_logic := '0';
begin
    busy <= '0' when s = IDLE else '1';
    err  <= bad;
    sd_clk <= sck; sd_cs_n <= not cs; sd_mosi <= tx(7) when brun = '1' else '1';

    ma  <= buf_a when s = IDLE else std_logic_vector(n(8 downto 0));
    md  <= buf_d when s = IDLE else rx;
    mwe <= buf_we when s = IDLE else iwe;
    process (clk) begin
        if rising_edge(clk) then
            if mwe = '1' then mem(to_integer(unsigned(ma))) <= md; end if;
            mq <= mem(to_integer(unsigned(ma)));
        end if;
    end process;
    buf_q <= mq;

    process (step, hc, v1, lba) begin
        arg <= (others => '0');
        case step is
            when CMD0  => code <= "000000";
            when CMD8  => code <= "001000"; arg <= x"000001AA";
            when CMD59 => code <= "111011"; arg <= x"00000001";
            when CMD55 => code <= "110111";
            when CMD41 => code <= "101001"; arg(30) <= not v1;
            when CMD58 => code <= "111010";
            when CMD16 => code <= "010000"; arg <= x"00000200";
            when CMD17 | CMD24 =>
                if step = CMD17 then code <= "010001"; else code <= "011000"; end if;
                if hc = '1' then arg(17 downto 0) <= lba; else arg(26 downto 9) <= lba; end if;
        end case;
    end process;

    process (clk)
        variable x : std_logic;
        procedure nxt (st : step_t) is                   -- start a command
        begin step <= st; s <= CMD; n <= (others => '0'); cs <= '1'; crc7 <= (others => '0'); end procedure;
        procedure fail is
        begin bad <= '1'; ready <= '0'; s <= TAIL; end procedure;
    begin
        if rising_edge(clk) then
            bdone <= '0'; bdone1 <= bdone; bgo <= '0'; iwe <= '0';
            -- time limits
            if ms = MS_CLK - 1 then ms <= 0; tmo <= tmo + 1; else ms <= ms + 1; end if;

            -- one byte, mode 0, high bit first
            if bgo = '1' then brun <= '1'; bitn <= "000"; div <= 0; sck <= '0';
            elsif brun = '1' then
                if fast = '1' or div = SLOW - 1 then
                    div <= 0; sck <= not sck;
                    if sck = '0' then
                        rx <= rx(6 downto 0) & sd_miso;
                        x := crc7(6) xor tx(7);
                        crc7 <= crc7(5 downto 3) & (crc7(2) xor x) & crc7(1 downto 0) & x;
                        if s = RDATA or s = RCRC then x := crc16(15) xor sd_miso; else x := crc16(15) xor tx(7); end if;
                        crc16 <= crc16(14 downto 12) & (crc16(11) xor x) & crc16(10 downto 5) & (crc16(4) xor x) & crc16(3 downto 0) & x;
                    else
                        tx <= tx(6 downto 0) & '1'; bitn <= bitn + 1;
                        if bitn = 7 then brun <= '0'; bdone <= '1'; end if;
                    end if;
                else div <= div + 1; end if;
            end if;

            case s is
                when IDLE =>
                    if rd = '1' or wr = '1' then
                        do_wr <= wr; bad <= '0'; tmo <= (others => '0'); ms <= 0; n <= (others => '0');
                        if ready = '1' then
                            if wr = '1' then nxt(CMD24); else nxt(CMD17); end if;
                        else s <= POWER; cs <= '0'; fast <= '0'; hc <= '0'; v1 <= '0'; end if;
                    end if;
                when others =>
                    if brun = '0' and bgo = '0' and bdone = '0' and bdone1 = '0' and iwe = '0' then
                        -- the byte to send in each state
                        bgo <= '1'; tx <= x"FF";
                        if s = CMD then
                            case to_integer(n(2 downto 0)) is
                                when 0 => null;
                                when 1 => tx <= "01" & code; crc7 <= (others => '0');
                                when 2 => tx <= arg(31 downto 24);
                                when 3 => tx <= arg(23 downto 16);
                                when 4 => tx <= arg(15 downto 8);
                                when 5 => tx <= arg(7 downto 0);
                                when others => tx <= crc7 & '1';
                            end case;
                        elsif s = WTOK and n = 1 then tx <= x"FE";
                        elsif s = WDATA then tx <= mq;
                        elsif s = WCRC then
                            if n(0) = '0' then tx <= crc16(15 downto 8); r <= crc16(7 downto 0); else tx <= r; end if;
                        end if;
                    end if;
                    if bdone = '1' then
                        n <= n + 1;
                        case s is
                            when IDLE  => null;
                            when POWER => if n = 11 then nxt(CMD0); end if;
                            when CMD   => if n = 6 then s <= R1; n <= (others => '0'); end if;
                            when R1    =>
                                r <= rx;
                                if rx(7) = '0' then
                                    n <= (others => '0');
                                    if step = CMD8 or step = CMD58 then s <= EXTRA; else s <= EVAL; end if;
                                elsif n = 9 then s <= EVAL; end if;
                            when EXTRA =>
                                if n = 0 and step = CMD58 then hc <= rx(6); end if;
                                if n = 3 then
                                    s <= EVAL;
                                    if step = CMD8 and rx /= x"AA" then r <= x"04"; end if;
                                end if;
                            when EVAL  =>
                                cs <= '0'; n <= (others => '0');
                                case step is
                                    when CMD0  =>
                                        if r = x"01" then nxt(CMD8);
                                        elsif tmo >= 100 then fail; else s <= POWER; end if;
                                    when CMD8  => v1 <= r(2); nxt(CMD59);
                                    when CMD59 => nxt(CMD55);
                                    when CMD55 => if r(7) = '1' then fail; else nxt(CMD41); end if;
                                    when CMD41 =>
                                        if r = x"00" then nxt(CMD58);
                                        elsif tmo >= 1000 or r(7) = '1' then fail; else nxt(CMD55); end if;
                                    when CMD58 => if v1 = '1' then hc <= '0'; end if; nxt(CMD16);
                                    when CMD16 =>
                                        if r /= x"00" then fail;
                                        else
                                            ready <= '1'; fast <= '1'; tmo <= (others => '0');
                                            if do_wr = '1' then nxt(CMD24); else nxt(CMD17); end if;
                                        end if;
                                    when CMD17 | CMD24 =>
                                        cs <= '1';
                                        if r /= x"00" then fail;
                                        elsif step = CMD17 then s <= RTOK; else s <= WTOK; end if;
                                end case;
                            when RTOK  =>
                                n <= (others => '0'); crc16 <= (others => '0');
                                if rx = x"FE" then s <= RDATA;
                                elsif rx /= x"FF" or tmo >= 500 then fail; end if;
                            when RDATA => iwe <= '1'; n <= n;
                            when RCRC  =>
                                if n = 1 then if crc16 = x"0000" then s <= TAIL; else fail; end if; end if;
                            when WTOK  => crc16 <= (others => '0'); if n = 1 then s <= WDATA; n <= (others => '0'); end if;
                            when WDATA => if n = 511 then s <= WCRC; n <= (others => '0'); end if;
                            when WCRC  => if n = 1 then s <= WRESP; end if;
                            when WRESP =>
                                if rx(4) = '0' and rx(0) = '1' then
                                    if rx(3 downto 1) = "010" then s <= WBUSY; else fail; end if;
                                elsif tmo >= 500 then fail; end if;
                            when WBUSY => if rx = x"FF" then s <= TAIL; elsif tmo >= 1000 then fail; end if;
                            when TAIL  => cs <= '0'; if cs = '0' then s <= IDLE; end if;
                        end case;
                    end if;
                    if iwe = '1' then                    -- the byte of RDATA is now in the buffer
                        n <= n + 1;
                        if n = 511 then s <= RCRC; n <= (others => '0'); end if;
                    end if;
            end case;
            if rst = '1' then
                s <= IDLE; ready <= '0'; bad <= '0'; brun <= '0'; sck <= '0'; cs <= '0';
            end if;
        end if;
    end process;
end architecture;
