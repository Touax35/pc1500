-- SPDX-License-Identifier: GPL-3.0-or-later
-- uPD4990AC_core: serial calendar clock. Synthesisable version of components/sim/uPD4990AC.vhd,
-- with no tri-state. uPD4990AC.vhd puts the open-drain pins around it.
--
-- Same behaviour. Changes:
--   * Every input (XTAL, CLK, STB, CS, DIN, C, OE) goes through a two-stage
--     synchroniser on sysclk before use, so the inputs may come from any
--     clock domain. The chip therefore sees its inputs two sysclk cycles
--     late. sysclk must be faster than CLK and XTAL, as before.
--   * DOUT and TP are open drain on the chip. Here each is one enable,
--     DOUT_OE and TP_OE: '1' = the pin is pulled low, '0' = released (the
--     external pull-up makes it '1'). So the pin level is "not X_OE".
--   * Nothing else differs; the time arithmetic was already synthesisable.
library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
use ieee.numeric_std.all;      -- unsigned type and to_integer conversion

entity uPD4990AC_core is
    port (
        -- Model clock. NOT a chip pin. All internal logic runs on this clock.
        -- It must be faster than CLK and XTAL: CLK can be up to 500 kHz on the
        -- chip and XTAL is 32.768 kHz, and both are sampled on sysclk edges.
        sysclk : in  std_logic;

        -- Command pins. C(0) = C0, C(1) = C1, C(2) = C2. Must be "111" for
        -- serial command transfer mode (datasheet command table, p.6).
        C      : in  std_logic_vector(2 downto 0);

        -- Strobe. A rising edge latches the command. Ignored while CS = '0'.
        STB    : in  std_logic;

        -- Chip select. '1' = enabled. '0' inhibits CLK and STB (datasheet p.4).
        CS     : in  std_logic;

        -- Serial data input. Sampled on the trailing (falling) edge of CLK.
        DIN    : in  std_logic;

        -- Serial shift clock. Data shifts on its trailing (falling) edge.
        CLK    : in  std_logic;

        -- Serial data output, N-channel open drain. '1' = pull DATA OUT low,
        -- '0' = release it. An external pull-up is required (datasheet
        -- application circuit).
        DOUT_OE : out std_logic;

        -- Timing pulse output, N-channel open drain, same convention as DOUT_OE.
        TP_OE   : out std_logic;

        -- Output enable. '1' = DOUT enabled. '0' = DOUT released (DOUT_OE = '0').
        -- In test mode DOUT is driven regardless of OE (datasheet p.10).
        OE     : in  std_logic;

        -- 32.768 kHz crystal oscillator input (the divider clock).
        XTAL   : in  std_logic
    );
end entity uPD4990AC_core;

architecture rtl of uPD4990AC_core is

    -- Operating modes selected by the latched command (datasheet p.6-8).
    type op_t is (OP_HOLD, OP_SHIFT, OP_SET, OP_READ);

    -- ---------------------------------------------------------------------
    -- Helper functions (BCD and calendar arithmetic)
    -- ---------------------------------------------------------------------

    -- BCD byte to integer, e.g. x"59" -> 59.
    function bcd2int (v : std_logic_vector(7 downto 0)) return natural is
    begin
        return to_integer(unsigned(v(7 downto 4))) * 10
             + to_integer(unsigned(v(3 downto 0)));
    end function bcd2int;

    -- Integer 0..99 to BCD byte, e.g. 59 -> x"59".
    function int2bcd (n : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(n / 10, 4))
             & std_logic_vector(to_unsigned(n mod 10, 4));
    end function int2bcd;

    -- Leap year. The datasheet uses multiples of 4 on the two-digit year, so
    -- year 00 (2000) is a leap year.
    function is_leap (yr : natural) return boolean is
    begin
        return (yr mod 4) = 0;
    end function is_leap;

    -- Days in a month (month 1..12, binary).
    function days_in_month (mo : natural; leap : boolean) return natural is
    begin
        case mo is
            when 2 =>
                if leap then return 29; else return 28; end if;
            when 4 | 6 | 9 | 11 =>
                return 30;
            when others =>
                return 31;
        end case;
    end function days_in_month;

    -- One second on the time counter.
    -- Layout (48 bits, MSB first):
    --   year[47:40] BCD 00..99 | month[39:36] binary 1..12 | week[35:32] binary 0..6
    --   day[31:24] BCD | hour[23:16] BCD 00..23 | minute[15:8] BCD | second[7:0] BCD
    function advance (ct_in : std_logic_vector(47 downto 0)) return std_logic_vector is
        variable sec, mn, hr, dy, wk, mo, yr : natural;
        variable new_day : boolean := false;
    begin
        sec := bcd2int(ct_in(7 downto 0));
        mn  := bcd2int(ct_in(15 downto 8));
        hr  := bcd2int(ct_in(23 downto 16));
        dy  := bcd2int(ct_in(31 downto 24));
        wk  := to_integer(unsigned(ct_in(35 downto 32)));
        mo  := to_integer(unsigned(ct_in(39 downto 36)));
        yr  := bcd2int(ct_in(47 downto 40));

        sec := sec + 1;
        if sec = 60 then
            sec := 0;
            mn  := mn + 1;
            if mn = 60 then
                mn := 0;
                hr := hr + 1;
                if hr = 24 then
                    hr := 0;
                    new_day := true;
                end if;
            end if;
        end if;

        if new_day then
            wk := (wk + 1) mod 7;
            if dy >= days_in_month(mo, is_leap(yr)) then
                dy := 1;
                mo := mo + 1;
                if mo = 13 then
                    mo := 1;
                    yr := (yr + 1) mod 100;
                end if;
            else
                dy := dy + 1;
            end if;
        end if;

        return int2bcd(yr)
             & std_logic_vector(to_unsigned(mo, 4))
             & std_logic_vector(to_unsigned(wk, 4))
             & int2bcd(dy)
             & int2bcd(hr)
             & int2bcd(mn)
             & int2bcd(sec);
    end function advance;

    -- ---------------------------------------------------------------------
    -- State
    -- ---------------------------------------------------------------------

    -- 15-stage binary divider clocked by XTAL. Bit k toggles every 2^k XTAL
    -- cycles, so bit k is a square wave at 32768 / 2^(k+1) Hz:
    --   bit 14 = 1 Hz (DATA OUT in REGISTER HOLD and TIME READ)
    --   bit 8  = 64 Hz, bit 6 = 256 Hz, bit 3 = 2048 Hz, bit 2 = 4096 Hz
    --   bit 1  = 8192 Hz (test mode 2)
    signal div      : unsigned(14 downto 0) := (others => '0');

    -- Previous sysclk samples of the external inputs, for edge detection.
    -- Two-stage synchronisers of the inputs.
    signal in_a, in_b : std_logic_vector(8 downto 0) := (others => '0');
    signal xtal_s, clk_s, stb_s, cs_s, din_s, oe_s : std_logic;
    signal c_s : std_logic_vector(2 downto 0);

    signal xtal_q   : std_logic := '0';
    signal clk_q    : std_logic := '0';
    signal stb_q    : std_logic := '0';

    -- 52-bit shift register. Layout (MSB first):
    --   command[51:48] | year[47:40] | month[39:36] | week[35:32] | day[31:24]
    --   | hour[23:16] | minute[15:8] | second[7:0]
    -- In 40-bit mode (C2 C1 C0 commands) bits [51:40] are not shifted or loaded.
    signal sr       : std_logic_vector(51 downto 0) := (others => '0');

    -- Time counter. Same layout as sr without the command nibble.
    -- Power-on value: year 00, month 1, week 0, day 01, time 00:00:00.
    -- The datasheet gives no power-on value; this is a model default.
    signal ct       : std_logic_vector(47 downto 0) := x"001001000000";

    signal mode     : op_t := OP_HOLD;

    -- TRUE while the serial command transfer mode (C = "111") is active.
    signal ser_act  : boolean := false;

    -- TRUE from TIME SET until the release sequence (000, 001, 011) completes.
    -- While TRUE the time counter does not advance.
    signal cnt_hold : boolean := false;
    signal rel_stage: natural range 0 to 2 := 0;

    -- TP source: divider tap (8 = 64 Hz, 6 = 256 Hz, 3 = 2048 Hz, 2 = 4096 Hz),
    -- or the interval timer output when tp_intv is TRUE.
    -- Power-on TP is 64 Hz (the datasheet's test-mode release state).
    signal tp_tap  : natural range 0 to 14 := 8;
    signal tp_intv : boolean := false;

    -- Interval timer. It counts half-second ticks. The output toggles every
    -- iv_n ticks, so its period is iv_n seconds (1, 10, 30 or 60 s).
    signal iv_n    : natural range 0 to 60 := 0;
    signal iv_cnt  : natural range 0 to 60 := 0;
    signal iv_run  : boolean := false;
    signal iv_out  : std_logic := '0';

    -- Test mode (set by serial command 1111). Mode 2 (OE = '1') feeds 8192 Hz
    -- to the seconds counter. Mode 1 (OE = '0') is not modelled.
    signal test_mode : boolean := false;

    -- Combinational outputs before open-drain conversion.
    signal dout_bit : std_logic;
    signal tp_bit   : std_logic;

begin

    -- Input synchronisers. Packing: XTAL, CLK, STB, CS, DIN, OE, C(2:0).
    sync : process (sysclk)
    begin
        if rising_edge(sysclk) then
            in_a <= XTAL & CLK & STB & CS & DIN & OE & C;
            in_b <= in_a;
        end if;
    end process sync;
    xtal_s <= in_b(8);
    clk_s  <= in_b(7);
    stb_s  <= in_b(6);
    cs_s   <= in_b(5);
    din_s  <= in_b(4);
    oe_s   <= in_b(3);
    c_s    <= in_b(2 downto 0);

    -- ---------------------------------------------------------------------
    -- Output selection
    -- ---------------------------------------------------------------------

    -- DATA OUT value: 1 Hz in REGISTER HOLD and TIME READ, shift LSB otherwise.
    dout_bit <= div(14) when (mode = OP_HOLD or mode = OP_READ) else sr(0);

    -- TP value: interval output, or the selected divider tap.
    tp_bit <= iv_out when tp_intv else div(tp_tap);

    -- Open drain: a '0' bit pulls the pin low, otherwise the pin is released.
    DOUT_OE <= '1' when (dout_bit = '0' and (oe_s = '1' or test_mode)) else '0';
    TP_OE   <= not tp_bit;

    -- ---------------------------------------------------------------------
    -- Main clocked process (sysclk)
    -- ---------------------------------------------------------------------
    main : process (sysclk)
        variable xr, clkf, stbr  : boolean;
        variable nxt             : unsigned(14 downto 0);
        variable t_half, t_1hz, t_8k : boolean;
        variable sec_tick        : boolean;
        variable code            : std_logic_vector(3 downto 0);
        variable ser_v           : boolean;
        variable cancel          : boolean;
        variable rel_clear       : boolean;
        variable n               : natural;
    begin
        if rising_edge(sysclk) then

            -- Edge detection on sysclk samples.
            -- CS low inhibits CLK and STB (datasheet p.4), so both edges are
            -- qualified by CS = '1'.
            xr   := (xtal_s = '1' and xtal_q = '0');
            clkf := (clk_q = '1' and clk_s = '0' and cs_s = '1');
            stbr := (stb_q = '0' and stb_s = '1' and cs_s = '1');
            xtal_q <= xtal_s;
            clk_q  <= clk_s;
            stb_q  <= stb_s;

            -- -----------------------------------------------------------------
            -- 15-stage divider and its tick events (on each XTAL rising edge)
            --   t_half : rising edge of bit 13, every 0.5 s
            --   t_1hz  : falling edge of bit 14 (wrap), every 1 s
            --   t_8k   : rising edge of bit 1, 8192 Hz
            -- -----------------------------------------------------------------
            t_half := false;
            t_1hz  := false;
            t_8k   := false;
            if xr then
                nxt    := div + 1;
                t_half := (div(13) = '0' and nxt(13) = '1');
                t_1hz  := (div(14) = '1' and nxt(14) = '0');
                t_8k   := (div(1) = '0' and nxt(1) = '1');
                div    <= nxt;
            end if;

            -- -----------------------------------------------------------------
            -- Time counter: one second per 1 s tick. In test mode 2 (OE = '1')
            -- the 8192 Hz tick is used instead. The counter does not advance
            -- while held.
            -- -----------------------------------------------------------------
            if test_mode and oe_s = '1' then
                sec_tick := t_8k;
            else
                sec_tick := t_1hz;
            end if;
            if sec_tick and not cnt_hold then
                ct <= advance(ct);
            end if;

            -- -----------------------------------------------------------------
            -- Interval timer: counts half-second ticks while running.
            -- -----------------------------------------------------------------
            if t_half and iv_run then
                if iv_cnt + 1 >= iv_n then
                    iv_cnt <= 0;
                    iv_out <= not iv_out;
                else
                    iv_cnt <= iv_cnt + 1;
                end if;
            end if;

            -- -----------------------------------------------------------------
            -- Serial shifting, on the trailing (falling) edge of CLK.
            --   Parallel command: SHIFT mode shifts the 40-bit register.
            --   Serial command mode: SHIFT mode shifts all 52 bits; in any
            --   other mode only the 4-bit command nibble is shifted, so a
            --   command can be sent at any time (datasheet p.7).
            -- -----------------------------------------------------------------
            if clkf then
                if ser_act then
                    if mode = OP_SHIFT then
                        sr <= din_s & sr(51 downto 1);
                    else
                        sr(51 downto 48) <= din_s & sr(51 downto 49);
                    end if;
                elsif mode = OP_SHIFT then
                    sr(39 downto 0) <= din_s & sr(39 downto 1);
                end if;
            end if;

            -- -----------------------------------------------------------------
            -- Command latch on the rising edge of STB.
            -- Parallel command: C = "000".."110" gives code "0"&C.
            -- Serial command:   C = "111" and code = command nibble in sr[51:48].
            -- The two code spaces are identical for 0000..0110, so one decoder
            -- serves both.
            -- -----------------------------------------------------------------
            rel_clear := false;
            if stbr then
                if c_s = "111" then
                    ser_v := true;
                    code  := sr(51 downto 48);
                else
                    ser_v := false;
                    code  := '0' & c_s;
                end if;

                -- Test mode is cancelled by parallel 000..110, and by serial
                -- 0000 or 0100..1110 (datasheet p.5, p.8). Serial 0001..0011 do
                -- not cancel it.
                if ser_v then
                    cancel := (code = "0000")
                           or (unsigned(code) >= 4 and unsigned(code) <= 14);
                else
                    cancel := true;
                end if;
                if cancel then
                    test_mode <= false;
                end if;

                -- Release sequence (datasheet p.7): TIME SET holds the counter
                -- until the commands 000, 001, 011 arrive in order (serial
                -- equivalents 0000, 0001, 0011). The last one releases the
                -- counter and clears divider stages 14..9 (the +/-15.625 ms
                -- accuracy comes from the 9 lower bits that are kept).
                if cnt_hold then
                    if code = "0000" then
                        rel_stage <= 1;
                    elsif code = "0001" and rel_stage = 1 then
                        rel_stage <= 2;
                    elsif code = "0011" and rel_stage = 2 then
                        cnt_hold  <= false;
                        rel_stage <= 0;
                        rel_clear := true;
                    else
                        rel_stage <= 0;
                    end if;
                end if;

                -- Command decode.
                case code is
                    when "0000" =>                      -- REGISTER HOLD
                        mode <= OP_HOLD;
                        if cancel then                  -- also releases test mode to 64 Hz
                            tp_tap  <= 8;
                            tp_intv <= false;
                        end if;

                    when "0001" =>                      -- REGISTER SHIFT
                        mode <= OP_SHIFT;

                    when "0010" =>                      -- TIME SET & COUNTER HOLD
                        mode     <= OP_SET;
                        cnt_hold <= true;
                        if ser_v then
                            ct <= sr(47 downto 0);      -- 52-bit form: year included
                        else
                            ct(39 downto 0) <= sr(39 downto 0);  -- 40-bit form: year ineffective
                        end if;

                    when "0011" =>                      -- TIME READ
                        mode <= OP_READ;
                        if ser_v then
                            sr(47 downto 0) <= ct;
                        else
                            sr(39 downto 0) <= ct(39 downto 0);
                        end if;

                    when "0100" =>                      -- TP = 64 Hz
                        tp_tap  <= 8;
                        tp_intv <= false;
                    when "0101" =>                      -- TP = 256 Hz
                        tp_tap  <= 6;
                        tp_intv <= false;
                    when "0110" =>                      -- TP = 2048 Hz
                        tp_tap  <= 3;
                        tp_intv <= false;
                    when "0111" =>                      -- TP = 4096 Hz (serial only)
                        tp_tap  <= 2;
                        tp_intv <= false;

                    when "1000" | "1001" | "1010" | "1011" =>
                        -- TP = 1 s / 10 s / 30 s / 60 s interval (counter reset & start)
                        case code is
                            when "1000" => n := 1;
                            when "1001" => n := 10;
                            when "1010" => n := 30;
                            when others => n := 60;
                        end case;
                        iv_n    <= n;
                        iv_cnt  <= 0;
                        iv_run  <= true;
                        iv_out  <= '0';
                        tp_intv <= true;

                    when "1100" =>                      -- INTERVAL OUTPUT FLAG RESET
                        iv_out <= '0';                  -- timer keeps running

                    when "1101" =>                      -- INTERVAL TIMER CLOCK RUN
                        iv_cnt <= 0;
                        iv_run <= true;

                    when "1110" =>                      -- INTERVAL TIMER CLOCK STOP
                        iv_run <= false;                -- output unchanged

                    when "1111" =>                      -- TEST MODE SET
                        test_mode <= true;

                    when others =>
                        null;
                end case;

                ser_act <= ser_v;
            end if;

            -- Divider clear from the release sequence. Placed last so it
            -- overrides the divider update made above in this clock.
            if rel_clear then
                div(14 downto 9) <= (others => '0');
            end if;

        end if;
    end process main;

end architecture rtl;
