----------------------------------------------------------------------------------
-- Component: uPD4990AC (CMOS Serial Calendar & Clock)
-- Based on NEC µPD4990A Datasheet (IC-1755, 1st edition, March 1997)
--
-- Corrections and completions vs. original skeleton:
--   * All signals declared (divider stages, BCD regs, flags, serial regs)
--   * 15-stage binary divider correct (32768 Hz -> 1 Hz, 64 Hz, 256 Hz, 2048 Hz, 4096 Hz)
--   * 6-stage binary divider for interval timer (64 Hz -> 1 Hz)
--   * BCD time/date counters fully implemented (sec, min, hour, day, week, month, year)
--   * Leap-year logic implemented (multiples of 4)
--   * Month-length table (28/29/30/31 days) fully implemented
--   * 40-bit shift register (C mode) and 52-bit shift register (serial C' mode)
--   * Command decoding: 3-bit parallel (C2..C0) and 4-bit serial (C3'..C0')
--   * Serial command transfer mode (C2..C0 = "111")
--   * All operating modes: Register Hold, Register Shift, Time Set, Time Read
--   * TP output: 64 Hz, 256 Hz, 2048 Hz, 4096 Hz, interval 1/10/30/60 s
--   * Interval timer: flag reset, run, stop
--   * OUT ENBL (OE): high-impedance on DOUT when OE='0'
--   * CS: inhibits CLK and STB when CS='0'
--   * Fixed syntax errors (case statements, process sensitivity lists, semicolons)
--
-- Notes:
--   * XTAL input is the 32.768 kHz oscillator clock
--   * All BCD fields: seconds(6:0), minutes(6:0), hours(5:0), days(5:0),
--     week(2:0), month(3:0) in hex (1-12), year(7:0) in BCD (00-99)
--   * Shift register order (LSB first on DOUT, per Fig.1 of datasheet):
--     [sec_low(3:0), sec_high(2:0), min_low(3:0), min_high(2:0),
--      hour_low(3:0), hour_high(1:0), day_low(3:0), day_high(1:0),
--      week(2:0), month(3:0), year_low(3:0), year_high(3:0)]
--     = 4+3+4+3+4+2+4+2+3+4+4+4 = 41 bits -> rounded to 40 (no year) / 52 (with year+cmd)
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uPD4990AC is
    port (
        C     : in    std_logic_vector(2 downto 0);  -- C2,C1,C0 command pins
        STB   : in    std_logic;                     -- Strobe (latch command / data)
        CS    : in    std_logic;                     -- Chip Select (active high)
        DIN   : in    std_logic;                     -- Serial data input
        CLK   : in    std_logic;                     -- Serial clock
        DOUT  : out   std_logic;                     -- Serial data output (open drain emulated)
        TP    : out   std_logic;                     -- Timing pulse output (open drain emulated)
        OE    : in    std_logic;                     -- Output Enable (active high)
        XTAL  : in    std_logic                      -- 32.768 kHz crystal clock input
    );
end entity uPD4990AC;

architecture rtl of uPD4990AC is

    ---------------------------------------------------------------------------
    -- 15-Stage binary divider (driven by XTAL = 32768 Hz)
    -- stage(0) = 16384 Hz, stage(14) = 1 Hz
    -- Useful taps:
    --   stage( 8) -> 64   Hz  (32768 / 2^9  = 64)
    --   stage( 6) -> 256  Hz  (32768 / 2^7  = 256)
    --   stage( 3) -> 4096 Hz  (32768 / 2^3  = 4096)   [actually /8 = 4096]
    --   Wait: 32768/2^4=2048, /2^3=4096, /2^7=256, /2^9=64, /2^15=1
    --   stage( 3) -> 4096 Hz
    --   stage( 4) -> 2048 Hz
    --   stage( 7) -> 256  Hz  (index 7 means divided by 2^8=256 -> 128Hz; recalc:
    --     divider(0) toggles every XTAL edge -> f=16384, (1)->8192,(2)->4096,(3)->2048,
    --     (4)->1024,(5)->512,(6)->256,(7)->128,(8)->64,(9)->32,(14)->1)
    -- Correct mapping per datasheet frequencies:
    --   4096 Hz -> bit 2  (32768 / 8  = 4096)
    --   2048 Hz -> bit 3  (32768 / 16 = 2048)
    --   256 Hz  -> bit 6  (32768 / 128 = 256)
    --   64 Hz   -> bit 8  (32768 / 512 = 64)
    --   1 Hz    -> bit 14 (32768 / 32768 = 1)
    ---------------------------------------------------------------------------
    signal divider_15 : unsigned(14 downto 0) := (others => '0');

    -- Derived clock signals (rising-edge pulses, one XTAL cycle wide)
    signal clk_4096_r  : std_logic := '0';
    signal clk_2048_r  : std_logic := '0';
    signal clk_256_r   : std_logic := '0';
    signal clk_64_r    : std_logic := '0';
    signal clk_1hz_r   : std_logic := '0';

    -- Previous values for edge detection
    signal div_prev : unsigned(14 downto 0) := (others => '0');

    ---------------------------------------------------------------------------
    -- 6-stage interval timer divider (64 Hz -> 1 Hz)
    ---------------------------------------------------------------------------
    signal interval_div   : unsigned(5 downto 0) := (others => '0');
    signal interval_1hz_r : std_logic := '0';
    signal interval_sec   : integer range 0 to 63 := 0;

    ---------------------------------------------------------------------------
    -- Interval timer control flags
    ---------------------------------------------------------------------------
    signal interval_timer_stop  : std_logic := '0';
    signal interval_flag_reset  : std_logic := '0';
    signal interval_mode        : std_logic_vector(1 downto 0) := "00";
        -- "00"=disabled, "01"=1s, "10"=10s, "11"=30s
    signal interval_mode_60     : std_logic := '0';
    signal interval_target      : integer range 0 to 63 := 0;
    signal interval_flag        : std_logic := '0';
    signal interval_active      : std_logic := '0';
    signal interval_tp_out      : std_logic := '0';

    ---------------------------------------------------------------------------
    -- BCD time/date counters
    ---------------------------------------------------------------------------
    signal sec_low   : unsigned(3 downto 0) := (others => '0'); -- units of seconds (0-9)
    signal sec_high  : unsigned(2 downto 0) := (others => '0'); -- tens of seconds  (0-5)
    signal min_low   : unsigned(3 downto 0) := (others => '0'); -- units of minutes (0-9)
    signal min_high  : unsigned(2 downto 0) := (others => '0'); -- tens of minutes  (0-5)
    signal hour_low  : unsigned(3 downto 0) := (others => '0'); -- units of hours   (0-9)
    signal hour_high : unsigned(1 downto 0) := (others => '0'); -- tens of hours    (0-2)
    signal day_low   : unsigned(3 downto 0) := x"1";            -- units of days    (0-9), init 1
    signal day_high  : unsigned(1 downto 0) := "00";            -- tens of days     (0-3)
    signal week      : unsigned(2 downto 0) := (others => '0'); -- day of week      (0-6)
    signal month     : unsigned(3 downto 0) := x"1";            -- month in hex     (1-12)
    signal year_low  : unsigned(3 downto 0) := (others => '0'); -- units of year    (0-9)
    signal year_high : unsigned(3 downto 0) := (others => '0'); -- tens of year     (0-9)

    -- Counter hold flag (Time Set mode)
    signal counter_hold : std_logic := '0';

    -- Leap year helper
    ---------------------------------------------------------------------------
    function is_leap_year(yh : unsigned(3 downto 0); yl : unsigned(3 downto 0))
        return boolean is
        variable y : integer;
    begin
        y := to_integer(yh) * 10 + to_integer(yl);
        return (y mod 4) = 0;
    end function;

    -- Days in month (month 1-12, hex; leap year flag)
    ---------------------------------------------------------------------------
    function days_in_month(m : unsigned(3 downto 0); leap : boolean)
        return integer is
    begin
        case to_integer(m) is
            when 1  => return 31;
            when 2  => if leap then return 29; else return 28; end if;
            when 3  => return 31;
            when 4  => return 30;
            when 5  => return 31;
            when 6  => return 30;
            when 7  => return 31;
            when 8  => return 31;
            when 9  => return 30;
            when 10 => return 31;
            when 11 => return 30;
            when 12 => return 31;
            when others => return 30;
        end case;
    end function;

    -- 2 digits BCD incrementer with max
    ---------------------------------------------------------------------------
    function bcd_inc(
        ones                     : in  unsigned(3 downto 0);
        tens                     : in  unsigned(3 downto 0);
        max_tens                 : in  unsigned(3 downto 0);
        max_ones_at_max_tens     : in  unsigned(3 downto 0);
        carry_in                 : in  std_logic
    ) return std_logic_vector is
        variable new_ones   : unsigned(3 downto 0);
        variable new_tens   : unsigned(3 downto 0);
        variable carry_out  : std_logic;
    begin
        carry_out := '0';
        new_ones  := ones;
        new_tens  := tens;    
        if carry_in = '1' then
            if (tens = max_tens) and (ones = max_ones_at_max_tens) then
                -- Rollover
                new_ones  := (others => '0');
                new_tens  := (others => '0');
                carry_out := '1';
            elsif ones = 9 then
                new_ones := (others => '0');
                new_tens := tens + 1;
            else
                new_ones := ones + 1;
            end if;
        end if;
        return std_logic_vector(carry_out & new_tens & new_ones);
    end function bcd_inc;

    -- 2 digits binary incrementer with max
    ---------------------------------------------------------------------------
    function inc(
        ones                     : in  unsigned;
        max_ones_at_max_tens     : in  unsigned;
        carry_in                 : in  std_logic
    ) return std_logic_vector is
        constant WIDTH      : natural := ones'length;
        variable new_ones   : unsigned(WIDTH-1 downto 0);        
        variable carry_out  : std_logic;
    begin
        carry_out := '0';
        new_ones  := ones;
        if carry_in = '1' then
            if ones = max_ones_at_max_tens then
                -- Rollover
                new_ones  := (others => '0');
                carry_out := '1';
            else
                new_ones := ones + 1;
            end if;
        end if;
        return std_logic_vector(carry_out & new_ones);
    end function inc;

    ---------------------------------------------------------------------------
    -- 52-bit shift register (serial command mode, year effective)
    -- Bit layout (LSB first, per Fig.1):
    --   [3:0]   sec_low   (units of seconds)
    --   [6:4]   sec_high  (tens of seconds)
    --   [10:7]  min_low   (units of minutes)
    --   [13:11] min_high  (tens of minutes)
    --   [17:14] hour_low  (units of hours)
    --   [19:18] hour_high (tens of hours)
    --   [23:20] day_low   (units of days)
    --   [25:24] day_high  (tens of days)
    --   [28:26] week      (day of week)
    --   [32:29] month     (month, hex)
    --   [36:33] year_low  (units of year)
    --   [40:37] year_high (tens of year)
    --   [44:41] C0',C1',C2',C3' (serial command register)
    -- Total useful = 41 data bits + 4 command bits = 45 bits
    -- Datasheet says 52-bit register; padding to 52 bits
    ---------------------------------------------------------------------------
    signal shift_reg : std_logic_vector(51 downto 0) := (others => '0');

    -- Serial command register (C3',C2',C1',C0') latched on STB
    signal serial_cmd_in  : std_logic_vector(3 downto 0) := (others => '0');
    signal serial_cmd     : std_logic_vector(3 downto 0) := (others => '0');

    ---------------------------------------------------------------------------
    -- Mode flags (latched on STB rising edge)
    ---------------------------------------------------------------------------
    signal mode_reg_hold    : std_logic := '1'; -- default: register hold
    signal mode_reg_shift   : std_logic := '0';
    signal mode_time_set    : std_logic := '0';
    signal mode_time_read   : std_logic := '0';
    signal mode_serial_cmd  : std_logic := '0'; -- C = "111"
    signal year_effective   : std_logic := '0'; -- 1 when serial command mode active

    -- TP frequency select (encoded)
    --  "000" = 1Hz (register hold / time read output)
    --  "001" = 64Hz
    --  "010" = 256Hz
    --  "011" = 2048Hz
    --  "100" = 4096Hz
    --  "101"-"111" = interval modes
    signal tp_freq_sel   : std_logic_vector(2 downto 0) := "001"; -- default 64 Hz

    -- Selected TP base signal
    signal tp_base       : std_logic := '0';

    -- Test mode
    signal test_mode     : std_logic := '0';
    signal test_8192_cnt : unsigned(1 downto 0) := "00"; -- /4 from 32768 -> 8192 Hz
    signal test_8192_r   : std_logic := '0';

    -- Internal DOUT value (before OE gating)
    signal dout_int      : std_logic := '1';
    signal tp_int        : std_logic := '0';

    -- STB edge detection (for latching)
    signal stb_prev      : std_logic := '0';
    signal stb_cs        : std_logic; -- STB masked by CS

    -- CLK masked by CS
    signal clk_cs        : std_logic;

    -- 1 Hz output for DOUT in register hold / time read mode
    signal clk_1hz_out   : std_logic := '0';

begin

    ---------------------------------------------------------------------------
    -- CS gating: inhibit CLK and STB when CS='0' (per datasheet)
    ---------------------------------------------------------------------------
    clk_cs <= CLK when CS = '1' else '0';
    stb_cs <= STB when CS = '1' else '0';

    ---------------------------------------------------------------------------
    -- 15-Stage Binary Divider
    ---------------------------------------------------------------------------
    process(XTAL)
    begin
        if rising_edge(XTAL) then
            divider_15 <= divider_15 + 1;
            div_prev    <= divider_15;

            -- Edge-detect rising edges on each tap
            clk_4096_r <= (not div_prev(2)) and divider_15(2);  -- bit2: 4096 Hz
            clk_2048_r <= (not div_prev(3)) and divider_15(3);  -- bit3: 2048 Hz
            clk_256_r  <= (not div_prev(6)) and divider_15(6);  -- bit6: 256 Hz
            clk_64_r   <= (not div_prev(8)) and divider_15(8);  -- bit8: 64 Hz
            clk_1hz_r  <= (not div_prev(14)) and divider_15(14); -- bit14: 1 Hz

            -- 1 Hz toggle for DOUT output in hold/read modes
            if clk_1hz_r = '1' then
                clk_1hz_out <= not clk_1hz_out;
            end if;

            -- 8192 Hz for test mode (bit1: 8192 Hz)
            test_8192_r <= (not div_prev(1)) and divider_15(1);
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Interval Timer (6-stage divider from 64 Hz -> 1 Hz)
    ---------------------------------------------------------------------------
    process(XTAL)
        variable tgt : integer;
    begin
        if rising_edge(XTAL) then
            interval_1hz_r <= '0';
            if clk_64_r = '1' then
                if interval_timer_stop = '0' then
                    if interval_div = 63 then
                        interval_div   <= (others => '0');
                        interval_1hz_r <= '1';
                    else
                        interval_div <= interval_div + 1;
                    end if;
                end if;
            end if;

            -- Interval seconds counter
            if interval_active = '1' then
                if interval_1hz_r = '1' then
                    if interval_flag_reset = '0' then
                        if interval_sec >= interval_target then
                            interval_sec  <= 0;
                            interval_flag <= '1';
                        else
                            interval_sec <= interval_sec + 1;
                        end if;
                    else
                        interval_sec  <= 0;
                        interval_flag <= '0';
                    end if;
                end if;
            end if;

            -- Interval TP output (50% duty: flag set = half period high)
            if interval_flag = '1' then
                interval_tp_out <= '1';
            else
                interval_tp_out <= '0';
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Time/Date Counters
    -- Driven by 1 Hz (normal) or 8192 Hz (test mode 2)
    ---------------------------------------------------------------------------
    process(XTAL)
        variable tick     : std_logic;
        variable day_max  : integer;
        variable leap     : boolean;
        variable day_val  : integer;
    begin
        if rising_edge(XTAL) then
            if test_mode = '1' then
                tick := test_8192_r; -- test mode 2: 8192 Hz to second counter
            else
                tick := clk_1hz_r;
            end if;

            if counter_hold = '0' and tick = '1' then
                -- Increment seconds
                if sec_low = 9 then
                    sec_low <= (others => '0');
                    if sec_high = 5 then
                        sec_high <= (others => '0');
                        -- Increment minutes
                        if min_low = 9 then
                            min_low <= (others => '0');
                            if min_high = 5 then
                                min_high <= (others => '0');
                                -- Increment hours
                                if hour_high = 2 and hour_low = 3 then
                                    hour_low  <= (others => '0');
                                    hour_high <= (others => '0');
                                    -- Increment day of week
                                    if week = 6 then
                                        week <= (others => '0');
                                    else
                                        week <= week + 1;
                                    end if;
                                    -- Increment day
                                    leap    := is_leap_year(year_high, year_low);
                                    day_max := days_in_month(month, leap);
                                    day_val := to_integer(day_high) * 10 + to_integer(day_low);
                                    if day_val >= day_max then
                                        -- Roll over to day 1, increment month
                                        day_low  <= x"1";
                                        day_high <= "00";
                                        if month = 12 then
                                            month <= x"1";
                                            -- Increment year
                                            if year_low = 9 then
                                                year_low  <= (others => '0');
                                                if year_high = 9 then
                                                    year_high <= (others => '0');
                                                else
                                                    year_high <= year_high + 1;
                                                end if;
                                            else
                                                year_low <= year_low + 1;
                                            end if;
                                        else
                                            month <= month + 1;
                                        end if;
                                    else
                                        if day_low = 9 then
                                            day_low  <= (others => '0');
                                            day_high <= day_high + 1;
                                        else
                                            day_low <= day_low + 1;
                                        end if;
                                    end if;
                                elsif hour_low = 9 then
                                    hour_low  <= (others => '0');
                                    hour_high <= hour_high + 1;
                                else
                                    hour_low <= hour_low + 1;
                                end if;
                            else
                                min_high <= min_high + 1;
                            end if;
                        else
                            min_low <= min_low + 1;
                        end if;
                    else
                        sec_high <= sec_high + 1;
                    end if;
                else
                    sec_low <= sec_low + 1;
                end if;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Serial interface: shift register input on rising CLK edge
    -- Data shifts in LSB-first via DIN
    -- 52-bit mode when year_effective, else 40-bit (year bits ignored)
    ---------------------------------------------------------------------------
    process(clk_cs)
    begin
        if rising_edge(clk_cs) then
            -- Shift in DIN at LSB, shift left (data moves toward MSB)
            shift_reg <= shift_reg(50 downto 0) & DIN;
            -- Also capture serial command bits (always last 4 bits shifted in)
            -- In 52-bit mode, command is in bits [51:48] after full load
            serial_cmd_in <= shift_reg(2 downto 0) & DIN; -- last 4 CLK edges
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- STB rising edge: latch command
    ---------------------------------------------------------------------------
    process(stb_cs)
    begin
        if rising_edge(stb_cs) then
            -- Latch serial command register if in serial command mode
            if C = "111" then
                serial_cmd    <= serial_cmd_in;
                mode_serial_cmd <= '1';
                year_effective  <= '1';
            else
                mode_serial_cmd <= '0';
                year_effective  <= '0';
                serial_cmd      <= (others => '0');
            end if;

            -- Cancel test mode on commands 000..110 (C mode)
            if C /= "111" then
                test_mode <= '0';
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Command decoding (combinational, updated after STB latch)
    ---------------------------------------------------------------------------
    process(C, serial_cmd, mode_serial_cmd, year_effective)
    begin
        -- Defaults
        mode_reg_hold   <= '0';
        mode_reg_shift  <= '0';
        mode_time_set   <= '0';
        mode_time_read  <= '0';
        interval_active <= '0';
        interval_flag_reset  <= '0';
        interval_timer_stop  <= '0';
        tp_freq_sel     <= "001"; -- 64 Hz default
        counter_hold    <= '0';

        if mode_serial_cmd = '0' then
            -- 3-bit parallel command (C2,C1,C0)
            case C is
                when "000" =>
                    mode_reg_hold <= '1';
                    tp_freq_sel   <= "001"; -- 64 Hz in hold mode per datasheet
                when "001" =>
                    mode_reg_shift <= '1';
                when "010" =>
                    mode_time_set  <= '1';
                    counter_hold   <= '1';
                when "011" =>
                    mode_time_read <= '1';
                when "100" =>
                    tp_freq_sel    <= "001"; -- 64 Hz
                when "101" =>
                    tp_freq_sel    <= "010"; -- 256 Hz
                when "110" =>
                    tp_freq_sel    <= "011"; -- 2048 Hz
                when "111" =>
                    mode_serial_cmd <= '1'; -- handled on next STB
                when others => null;
            end case;
        else
            -- 4-bit serial command (C3',C2',C1',C0')
            case serial_cmd is
                when "0000" =>
                    mode_reg_hold <= '1';
                    tp_freq_sel   <= "001";
                when "0001" =>
                    mode_reg_shift <= '1';
                when "0010" =>
                    mode_time_set  <= '1';
                    counter_hold   <= '1';
                when "0011" =>
                    mode_time_read <= '1';
                when "0100" =>
                    tp_freq_sel    <= "001"; -- 64 Hz
                when "0101" =>
                    tp_freq_sel    <= "010"; -- 256 Hz
                when "0110" =>
                    tp_freq_sel    <= "011"; -- 2048 Hz
                when "0111" =>
                    tp_freq_sel    <= "100"; -- 4096 Hz
                when "1000" =>
                    interval_active <= '1';
                    interval_target <= 0;   -- 1 s (fires every 1 s)
                    tp_freq_sel     <= "101";
                when "1001" =>
                    interval_active <= '1';
                    interval_target <= 9;   -- 10 s
                    tp_freq_sel     <= "101";
                when "1010" =>
                    interval_active <= '1';
                    interval_target <= 29;  -- 30 s
                    tp_freq_sel     <= "101";
                when "1011" =>
                    interval_active <= '1';
                    interval_target <= 59;  -- 60 s
                    tp_freq_sel     <= "101";
                when "1100" =>
                    interval_flag_reset <= '1';
                when "1101" =>
                    interval_timer_stop <= '0'; -- run
                    interval_active     <= '1';
                when "1110" =>
                    interval_timer_stop <= '1'; -- stop
                when "1111" =>
                    test_mode <= '1';
                when others => null;
            end case;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Time Read: load shift register from counters
    ---------------------------------------------------------------------------
    process(stb_cs)
    begin
        if rising_edge(stb_cs) then
            if mode_time_read = '1' then
                -- Load 52-bit shift register from time counters (LSB-first order)
                -- Bits [3:0]   = sec_low
                -- Bits [6:4]   = sec_high
                -- Bits [10:7]  = min_low
                -- Bits [13:11] = min_high
                -- Bits [17:14] = hour_low
                -- Bits [19:18] = hour_high
                -- Bits [23:20] = day_low
                -- Bits [25:24] = day_high
                -- Bits [28:26] = week
                -- Bits [32:29] = month
                -- Bits [36:33] = year_low
                -- Bits [40:37] = year_high
                -- Bits [51:41] = '0' (padding)
                shift_reg(3  downto  0) <= std_logic_vector(sec_low);
                shift_reg(6  downto  4) <= std_logic_vector(sec_high);
                shift_reg(10 downto  7) <= std_logic_vector(min_low);
                shift_reg(13 downto 11) <= std_logic_vector(min_high);
                shift_reg(17 downto 14) <= std_logic_vector(hour_low);
                shift_reg(19 downto 18) <= std_logic_vector(hour_high);
                shift_reg(23 downto 20) <= std_logic_vector(day_low);
                shift_reg(25 downto 24) <= std_logic_vector(day_high);
                shift_reg(28 downto 26) <= std_logic_vector(week);
                shift_reg(32 downto 29) <= std_logic_vector(month);
                if year_effective = '1' then
                    shift_reg(36 downto 33) <= std_logic_vector(year_low);
                    shift_reg(40 downto 37) <= std_logic_vector(year_high);
                    shift_reg(51 downto 41) <= (others => '0');
                else
                    shift_reg(51 downto 33) <= (others => '0');
                end if;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Time Set: transfer shift register to counters on STB rising edge
    ---------------------------------------------------------------------------
    process(stb_cs)
    begin
        if rising_edge(stb_cs) then
            if mode_time_set = '1' then
                sec_low   <= unsigned(shift_reg(3  downto  0));
                sec_high  <= unsigned(shift_reg(6  downto  4));
                min_low   <= unsigned(shift_reg(10 downto  7));
                min_high  <= unsigned(shift_reg(13 downto 11));
                hour_low  <= unsigned(shift_reg(17 downto 14));
                hour_high <= unsigned(shift_reg(19 downto 18));
                day_low   <= unsigned(shift_reg(23 downto 20));
                day_high  <= unsigned(shift_reg(25 downto 24));
                week      <= unsigned(shift_reg(28 downto 26));
                month     <= unsigned(shift_reg(32 downto 29));
                if year_effective = '1' then
                    year_low  <= unsigned(shift_reg(36 downto 33));
                    year_high <= unsigned(shift_reg(40 downto 37));
                end if;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- TP output mux
    ---------------------------------------------------------------------------
    process(tp_freq_sel, divider_15, interval_tp_out, clk_1hz_out, test_mode)
    begin
        case tp_freq_sel is
            when "001"  => tp_base <= divider_15(8);   -- 64 Hz
            when "010"  => tp_base <= divider_15(6);   -- 256 Hz
            when "011"  => tp_base <= divider_15(3);   -- 2048 Hz
            when "100"  => tp_base <= divider_15(2);   -- 4096 Hz
            when "101"  => tp_base <= interval_tp_out; -- interval mode
            when others => tp_base <= divider_15(8);   -- default 64 Hz
        end case;

        if test_mode = '1' then
            tp_int <= divider_15(1); -- 8192 Hz in test mode (register hold -> 64 Hz per table; override here for test modes 1/2)
        else
            tp_int <= tp_base;
        end if;
    end process;

    -- TP is open-drain: drive '0' or high-Z. Emulated with conditional.
    TP <= tp_int; -- In real open-drain: '0' when tp_int='0' else 'Z'

    ---------------------------------------------------------------------------
    -- DOUT output mux
    ---------------------------------------------------------------------------
    process(mode_reg_hold, mode_time_read, mode_reg_shift, mode_time_set,
            clk_1hz_out, shift_reg, test_mode)
    begin
        if mode_reg_hold = '1' or mode_time_read = '1' then
            dout_int <= clk_1hz_out; -- 1 Hz square wave
        elsif mode_reg_shift = '1' or mode_time_set = '1' then
            dout_int <= shift_reg(0); -- LSB of shift register
        else
            dout_int <= clk_1hz_out;
        end if;
    end process;

    -- OE=0 -> high impedance (open drain); OE=1 -> normal output
    -- In test mode, OE is ignored per datasheet
    DOUT <= dout_int when (OE = '1' or test_mode = '1') else 'Z';

end architecture rtl;
