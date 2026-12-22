-- SPDX-License-Identifier: GPL-3.0-or-later
-- vc_iec: the drive side of the Commodore serial bus, one byte at a time.
-- Requirements VC-5 to VC-19 of the VC 1541 specification (README.md gives the path).
--
-- The sequencer decodes all bytes, also the commands under ATN. This block holds DATA low until the
-- sequencer accepts the next byte, so the sequencer has no time limit.
--
--   ctl_we       writes the role and the two flags at the same time:
--     ctl(1:0)   role: 0 none, 1 listener, 2 talker, 3 not addressed (release all lines until the
--                end of ATN)
--     ctl(2)     arm: accept one more byte
--     ctl(3)     ack: the byte in rx_data was used. The end of ATN is not handled before this
--   tx_we        gives the next byte to send. tx_eoi marks the last byte
--   st           0 rx_valid, 1 last byte flag of rx, 2 rx came under ATN, 3 tx_full, 4 ATN is low,
--                5 tx_drop: ATN came before the listener confirmed the byte, 6 the turnaround is done.
--                Role 0 after bit 6 releases the lines without data (VC-13)
--
-- Bus lines: '1' = released, '0' = low. *_pull = '1' pulls the line low.
-- SPEED divides all times. Use it only in a simulation.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vc_iec is
    generic (
        CLK_HZ : positive := 27000000;
        SPEED  : positive := 1
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        atn_i     : in  std_logic;
        clk_i     : in  std_logic;
        data_i    : in  std_logic;
        clk_pull  : out std_logic;
        data_pull : out std_logic;
        fast      : in  std_logic;                      -- '1' after UI-: the bit times of the VIC-20
        ctl       : in  std_logic_vector(3 downto 0);
        ctl_we    : in  std_logic;
        rx_data   : out std_logic_vector(7 downto 0);
        tx_data   : in  std_logic_vector(7 downto 0);
        tx_eoi    : in  std_logic;
        tx_we     : in  std_logic;
        st        : out std_logic_vector(6 downto 0)
    );
end entity;

architecture rtl of vc_iec is
    constant US : positive := CLK_HZ / 1000000 / SPEED;   -- clocks per microsecond
    type state_t is (IDLE, IGNORE, L_SYNC, L_ARM, L_RDY, L_EOI, L_HI, L_LO, DECODE,
                     T_TURN, T_HOLD, T_IDLE, T_RDY, T_EOI1, T_EOI2, T_GAP, T_SET, T_VALID, T_ACK);
    signal s        : state_t := IDLE;
    signal a, c, d  : std_logic_vector(1 downto 0) := "11";   -- synchronisers
    signal atn, ck, dt : std_logic;
    signal in_atn   : std_logic := '0';
    signal role     : std_logic_vector(1 downto 0) := "00";
    signal armed    : std_logic := '0';
    signal pre      : natural range 0 to US - 1 := 0;
    signal t        : unsigned(8 downto 0) := (others => '0');   -- microseconds in this state
    signal eoi, rx_v, rx_e, rx_a, tx_f, tx_e, tx_d : std_logic := '0';
    signal sh, tsh  : std_logic_vector(7 downto 0) := (others => '0');
    signal talking  : std_logic;
    signal n        : unsigned(2 downto 0) := (others => '0');
begin
    atn <= a(1); ck <= c(1); dt <= d(1);
    st <= talking & tx_d & (not atn) & tx_f & rx_a & rx_e & rx_v;
    rx_data <= sh;
    talking <= '1' when s = T_IDLE or s = T_RDY or s = T_EOI1 or s = T_EOI2 or s = T_GAP or s = T_SET or s = T_VALID or s = T_ACK else '0';

    process (clk)
        variable nx : state_t;
        variable bit_t : natural range 0 to 80;
    begin
        if rising_edge(clk) then
            a <= a(0) & atn_i; c <= c(0) & clk_i; d <= d(0) & data_i;
            nx := s;
            if pre = US - 1 then
                pre <= 0;
                if t /= 511 then t <= t + 1; end if;
            else pre <= pre + 1; end if;
            if fast = '1' then bit_t := 30; else bit_t := 74; end if;

            if ctl_we = '1' then
                role <= ctl(1 downto 0);
                if ctl(2) = '1' then armed <= '1'; end if;
                if ctl(3) = '1' then rx_v <= '0'; end if;
            end if;
            if tx_we = '1' then tsh <= tx_data; tx_e <= tx_eoi; tx_f <= '1'; tx_d <= '0'; end if;

            case s is
                when IDLE   => null;
                when IGNORE => null;
                -- listener
                when L_SYNC => if ck = '0' then nx := L_ARM; end if;
                when L_ARM  =>
                    eoi <= '0'; n <= "000";
                    -- 60 us: the controller must have time to see the confirmation of the byte
                    if in_atn = '1' and rx_v = '0' and role = "11" and t >= 60 then nx := IGNORE;
                    elsif in_atn = '0' and rx_v = '0' and role /= "01" then nx := IDLE;
                    elsif ck = '1' and armed = '1' and rx_v = '0' then nx := L_RDY; end if;
                when L_RDY  =>
                    if ck = '0' then nx := L_HI;
                    elsif t = 256 and eoi = '0' then nx := L_EOI; end if;
                when L_EOI  => eoi <= '1'; if t = 61 then nx := L_RDY; end if;
                when L_HI   => if ck = '1' then sh <= dt & sh(7 downto 1); nx := L_LO; end if;
                when L_LO   =>
                    if ck = '0' then
                        n <= n + 1; nx := L_HI;
                        if n = 7 then
                            nx := L_ARM; rx_v <= '1'; rx_e <= eoi; rx_a <= in_atn; armed <= '0';
                        end if;
                    end if;
                -- end of ATN: wait until the sequencer has used the last command
                when DECODE =>
                    if rx_v = '0' then
                        case role is
                            when "01"   => nx := L_SYNC;
                            when "10"   => nx := T_TURN;
                            when others => nx := IDLE;
                        end case;
                    end if;
                -- talker
                when T_TURN => if ck = '1' then nx := T_HOLD; end if;
                when T_HOLD => if t = 81 then nx := T_IDLE; end if;
                when T_IDLE =>
                    n <= "000";
                    if role /= "10" then nx := IDLE;
                    elsif tx_f = '1' and t >= 101 then nx := T_RDY; end if;
                when T_RDY  =>
                    if dt = '1' and t >= 2 then
                        if tx_e = '1' then nx := T_EOI1; else nx := T_GAP; end if;
                    end if;
                when T_EOI1 => if dt = '0' then nx := T_EOI2; end if;
                when T_EOI2 => if dt = '1' then nx := T_GAP; end if;
                when T_GAP  => if t = 41 then nx := T_SET; end if;
                when T_SET  => if t = bit_t then nx := T_VALID; end if;
                when T_VALID =>
                    if t = bit_t then
                        n <= n + 1; tsh <= '0' & tsh(7 downto 1);
                        if n = 7 then nx := T_ACK; else nx := T_SET; end if;
                    end if;
                when T_ACK  => if t >= 4 and dt = '0' then tx_f <= '0'; nx := T_IDLE; end if;
            end case;

            -- ATN has priority over all states
            if atn = '0' and in_atn = '0' then
                in_atn <= '1'; nx := L_SYNC; eoi <= '0'; n <= "000";
                if role = "11" then role <= "00"; end if;
                if tx_f = '1' then tx_f <= '0'; tx_d <= '1'; end if;
            elsif in_atn = '1' and tx_f = '1' then             -- the program gave a byte too late
                tx_f <= '0'; tx_d <= '1';
            end if;
            if atn = '1' and in_atn = '1' then
                in_atn <= '0';
                if s = IGNORE then nx := IDLE; else nx := DECODE; end if;
            end if;

            if nx /= s then pre <= 0; t <= (others => '0'); end if;
            s <= nx;
            if rst = '1' then
                s <= IDLE; in_atn <= '0'; role <= "00"; armed <= '0'; rx_v <= '0'; tx_f <= '0'; tx_d <= '0';
            end if;
        end if;
    end process;

    -- The last term is the gate of VC-5: it answers ATN before the state machine does.
    data_pull <= '1' when s = L_SYNC or s = L_ARM or s = L_EOI or s = DECODE or s = T_TURN
                       or ((s = T_SET or s = T_VALID) and tsh(0) = '0')
                       or (atn_i = '0' and in_atn = '0' and rst = '0') else '0';
    clk_pull  <= '1' when s = T_HOLD or s = T_IDLE or s = T_SET or s = T_ACK else '0';
end architecture;
