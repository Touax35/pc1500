-- SPDX-License-Identifier: GPL-3.0-or-later
-- Cassette side of the CE-150: remote relays, tape recorder output (CMT OUT to bytes) and
-- tape player input (bytes to CMT IN).
--
-- Format (Technical Reference page 68, and the ROM: G = 17H, F = 63H): a byte is a start bit,
-- 8 data bits, LSB first, and 2 stop bits. Each bit lasts BIT_POS pOS periods (4096). The LH5810 of the
-- PC-1500 makes SD0 = SX0 * FX + /SX0 * FY. A 1 bit is FX (period 512 pOS, about 2.5 kHz), a 0 bit
-- is FY (period 1024 pOS, about 1.27 kHz). FX and FY run free: they are not in phase with the bits.
--
-- Demodulator: it times the edges of CMT_OUT in pOS periods. An interval of SHORT_MAX pOS or more is
-- a half period of FY. A long interval after the leader tone starts a frame. Each bit is read at its
-- middle from the interval that holds that moment: short = 1, long = 0. The start must read 0 and the
-- stops 1, else the frame is dropped.
--
-- Encoder: the same waveform for the bytes of the host, with the free running FX and FY, on CMT_IN.
-- While a relay is on and no byte is ready, it sends the 1 tone (the leader). The first byte starts
-- LEAD_POS pOS periods after the relay came on. With the relay off, CMT_IN is 1.
--
-- Relays (ROM routines BF11H and BF43H): a pulse on PA1 turns remote 0 on, PA2 turns it off. PA3 turns
-- remote 1 on, PA4 turns it off. RELAY(0) and RELAY(1) show them.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity CE150_cmt is
    generic (
        BIT_POS   : positive := 4096;
        SHORT_MAX : positive := 384;        -- pOS: shorter is FX (1), this or longer is FY (0)
        LEAD_POS  : positive := 3000000     -- leader tone before the first byte, about 2.3 s
    );
    port (
        clk       : in  std_logic;
        RESET     : in  std_logic;
        PHI_OS    : in  std_logic;
        CMT_OUT   : in  std_logic;                      -- SD0 of the PC-1500 LH5810
        CMT_IN    : out std_logic;                      -- to PB2 of the PC-1500 LH5810
        PA        : in  std_logic_vector(7 downto 0);   -- PA pin values of the CE-150 LH5811
        TXB_DATA  : out std_logic_vector(7 downto 0);   -- byte recorded (CSAVE)
        TXB_VALID : out std_logic;                      -- one clk pulse
        RXB_DATA  : in  std_logic_vector(7 downto 0);   -- byte to play (CLOAD)
        RXB_VALID : in  std_logic;
        RELAY     : out std_logic_vector(1 downto 0);
        FILL      : out unsigned(4 downto 0)            -- bytes waiting in the play queue (0 to 16)
    );
end entity;

architecture rtl of CE150_cmt is
    signal pos_q, tick : std_logic := '0';
    signal pa_q        : std_logic_vector(7 downto 0) := (others => '0');
    signal relay_r     : std_logic_vector(1 downto 0) := "00";

    -- demodulator
    signal cmt_q       : std_logic := '1';
    signal age         : unsigned(15 downto 0) := (others => '0');
    signal d_frame     : std_logic := '0';
    signal ft, next_s  : unsigned(15 downto 0) := (others => '0');
    signal kbit        : natural range 0 to 10 := 0;
    signal sh          : std_logic_vector(7 downto 0) := (others => '0');

    -- encoder
    type fifo_t is array (0 to 15) of std_logic_vector(7 downto 0);
    signal fifo        : fifo_t;
    signal wp, rp      : unsigned(3 downto 0) := (others => '0');
    signal cnt         : unsigned(4 downto 0) := (others => '0');   -- queue fill
    signal fcnt        : unsigned(11 downto 0) := (others => '0');  -- free running, FX and FY
    signal e_t         : unsigned(15 downto 0) := (others => '0');
    signal e_k         : natural range 0 to 11 := 0;
    signal e_busy      : std_logic := '0';
    signal e_sh        : std_logic_vector(7 downto 0) := (others => '0');
    signal e_bit       : std_logic := '1';
    signal lead        : unsigned(23 downto 0) := (others => '0');
begin
    RELAY <= relay_r;
    FILL  <= cnt;

    process (clk)
        variable iv      : unsigned(15 downto 0);
        variable long    : boolean;
        variable pop     : boolean;
        variable push    : boolean;
        variable relay_on : boolean;
    begin
        if rising_edge(clk) then
            pos_q <= PHI_OS;
            tick  <= PHI_OS and not pos_q;
            TXB_VALID <= '0';

            ------------------------------------------------------------ relays
            pa_q <= PA;
            if RESET = '1' then
                pa_q <= PA; relay_r <= "00";
            else
                if PA(1) = '1' and pa_q(1) = '0' then relay_r(0) <= '1'; end if;
                if PA(2) = '1' and pa_q(2) = '0' then relay_r(0) <= '0'; end if;
                if PA(3) = '1' and pa_q(3) = '0' then relay_r(1) <= '1'; end if;
                if PA(4) = '1' and pa_q(4) = '0' then relay_r(1) <= '0'; end if;
            end if;
            relay_on := relay_r /= "00";

            ------------------------------------------------------------ demodulator
            cmt_q <= CMT_OUT;
            if tick = '1' then
                if age /= x"FFFF" then age <= age + 1; end if;
                if d_frame = '1' then
                    ft <= ft + 1;
                    if ft > to_unsigned(12 * BIT_POS, 16) then d_frame <= '0'; end if;   -- lost
                end if;
            end if;
            if RESET = '1' then
                d_frame <= '0'; age <= (others => '0');
            elsif (CMT_OUT = '0' or CMT_OUT = '1') and (cmt_q = '0' or cmt_q = '1') and CMT_OUT /= cmt_q then
                iv := age; age <= (others => '0');
                long := iv >= to_unsigned(SHORT_MAX, 16);
                if d_frame = '0' then
                    if long then
                        d_frame <= '1'; ft <= iv; next_s <= to_unsigned(BIT_POS / 2, 16); kbit <= 0;
                    end if;
                elsif ft >= next_s then
                    next_s <= next_s + to_unsigned(BIT_POS, 16);
                    if kbit = 0 then
                        if not long then d_frame <= '0'; else kbit <= 1; end if;
                    elsif kbit <= 8 then
                        if long then sh <= '0' & sh(7 downto 1); else sh <= '1' & sh(7 downto 1); end if;
                        kbit <= kbit + 1;
                    elsif kbit = 9 then
                        if long then d_frame <= '0'; else kbit <= 10; end if;
                    else
                        d_frame <= '0';
                        if not long then TXB_DATA <= sh; TXB_VALID <= '1'; end if;
                    end if;
                end if;
            end if;

            ------------------------------------------------------------ encoder
            pop  := false;
            push := RXB_VALID = '1' and cnt /= 16;
            if push then
                fifo(to_integer(wp)) <= RXB_DATA; wp <= wp + 1;
            end if;
            if tick = '1' then
                fcnt <= fcnt + 1;
                if not relay_on then
                    lead <= (others => '0'); e_busy <= '0'; e_t <= (others => '0'); e_bit <= '1';
                else
                    if lead < to_unsigned(LEAD_POS, 24) then lead <= lead + 1; end if;
                    if e_t = to_unsigned(BIT_POS - 1, 16) then
                        e_t <= (others => '0');
                        if e_busy = '1' and e_k < 11 then
                            e_k <= e_k + 1;
                            if e_k + 1 <= 8 then
                                e_bit <= e_sh(0); e_sh <= '1' & e_sh(7 downto 1);
                            else
                                e_bit <= '1';
                            end if;
                        else
                            -- idle, or the 12th slot (after the 2 stop bits, the TD slot of the LH5810) has ended: next byte?
                            if lead >= to_unsigned(LEAD_POS, 24) and (cnt /= 0) then
                                e_sh <= fifo(to_integer(rp)); rp <= rp + 1; pop := true;
                                e_busy <= '1'; e_k <= 0; e_bit <= '0';
                            else
                                e_busy <= '0'; e_bit <= '1';
                            end if;
                        end if;
                    else
                        e_t <= e_t + 1;
                    end if;
                end if;
            end if;
            if push and not pop then cnt <= cnt + 1;
            elsif pop and not push then cnt <= cnt - 1; end if;
            if RESET = '1' then wp <= (others => '0'); rp <= (others => '0'); cnt <= (others => '0'); end if;
        end if;
    end process;

    -- SD0 = SX0 * FX + /SX0 * FY, as the LH5810 (FX = bit 8, FY = bit 9 of the divider)
    CMT_IN <= '1' when relay_r = "00" else
              fcnt(8) when e_bit = '1' else fcnt(9);
end architecture;
