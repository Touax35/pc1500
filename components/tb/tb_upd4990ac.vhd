-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Testbench : tb_upd4990ac
-- File      : components/tb/tb_upd4990ac.vhd
-- Tests     : uPD4990AC model (components/sim/uPD4990AC.vhd)
-- Run       : (from the project root) ghdl -a --std=08 components/sim/uPD4990AC.vhd components/tb/tb_upd4990ac.vhd
--             ghdl -e --std=08 tb_upd4990ac
--             ghdl -r --std=08 tb_upd4990ac --stop-time=50ms
-- Timing    : sysclk = 100 MHz (10 ns). XTAL = sysclk / 4, so one XTAL period
--             is 40 ns. One datasheet second is 32768 XTAL periods, which is
--             SECOND below (about 1.31 ms of simulated time). All waits are
--             written as multiples of SECOND, so the test does not depend on
--             the XTAL frequency.
-- Readback  : the time is read through the chip's own serial interface
--             (TIME READ, then REGISTER SHIFT, sampling DATA OUT before each
--             CLK pulse), because GHDL external names fail in this installation.
-- Pass      : the run ends with "ALL CHECKS PASSED" and no "FAIL" line.
--
-- DOUT and TP are open drain. The testbench drives 'H' on both (external
-- pull-up), so a released pin reads as '1'.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_upd4990ac is
end entity tb_upd4990ac;

architecture sim of tb_upd4990ac is

    constant SYS_HALF   : time := 5 ns;          -- sysclk = 100 MHz
    constant XTAL_HALF  : time := 20 ns;         -- XTAL period = 4 * SYS_HALF = 40 ns
    constant SECOND     : time := 32768 * 2 * XTAL_HALF;   -- one datasheet second
    constant BIT_GAP    : time := 100 ns;        -- serial timing, >> sysclk period

    signal sysclk : std_logic := '0';
    signal XTAL   : std_logic := '0';
    signal C      : std_logic_vector(2 downto 0) := "000";
    signal STB    : std_logic := '0';
    signal CS     : std_logic := '1';
    signal DIN    : std_logic := '0';
    signal CLK    : std_logic := '0';
    signal OE     : std_logic := '1';
    signal DOUT   : std_logic;
    signal TP     : std_logic;

    -- Expected 40-bit time: month 7, week 3, day 25, hour 12, minute 34, second 56.
    -- Layout (MSB first): month[39:36] week[35:32] day[31:24] hour[23:16]
    --                     minute[15:8] second[7:0]
    constant WANT40 : std_logic_vector(39 downto 0) := x"7325123456";

    -- Serial command nibbles (C3' C2' C1' C0'). Typed as (3 downto 0) so that
    -- v(0) is C0', the first bit sent. A string literal would index from 0 with
    -- its leftmost character first, which reverses the order.
    constant NIB_0111 : std_logic_vector(3 downto 0) := "0111";   -- TP 4096 Hz
    constant NIB_1000 : std_logic_vector(3 downto 0) := "1000";   -- TP 1 s interval

begin

    -- Clocks
    sysclk <= not sysclk after SYS_HALF;
    XTAL   <= not XTAL after XTAL_HALF;

    -- External pull-ups on the open drain outputs
    DOUT <= 'H';
    TP   <= 'H';

    dut : entity work.uPD4990AC
        port map (
            sysclk => sysclk, C => C, STB => STB, CS => CS, DIN => DIN,
            CLK => CLK, DOUT => DOUT, TP => TP, OE => OE, XTAL => XTAL);

    stim : process

        variable nfail  : natural := 0;
        variable t1, t2 : time;
        variable rd     : std_logic_vector(39 downto 0);

        -- Count and report one check.
        procedure check (cond : boolean; msg : string) is
        begin
            if cond then
                report "PASS: " & msg severity note;
            else
                nfail := nfail + 1;
                report "FAIL: " & msg severity error;
            end if;
        end procedure check;

        -- Present C and pulse STB high.
        procedure strobe (c_val : std_logic_vector(2 downto 0)) is
        begin
            C <= c_val;
            wait for BIT_GAP;
            STB <= '1';
            wait for BIT_GAP;
            STB <= '0';
            wait for BIT_GAP;
        end procedure strobe;

        -- One serial bit: present DIN, raise CLK, lower CLK.
        -- The model shifts on the falling edge of CLK.
        procedure clock_bit (b : std_logic) is
        begin
            DIN <= b;
            wait for BIT_GAP;
            CLK <= '1';
            wait for BIT_GAP;
            CLK <= '0';
            wait for BIT_GAP;
        end procedure clock_bit;

        -- Send the n low bits of v, LSB first (v(0) first).
        procedure send_lsb_first (v : std_logic_vector; n : natural) is
        begin
            for i in 0 to n - 1 loop
                clock_bit(v(v'low + i));
            end loop;
        end procedure send_lsb_first;

        -- Read the 40-bit time: TIME READ copies the counter to the shift
        -- register, REGISTER SHIFT makes DATA OUT show the LSB. DATA OUT is
        -- sampled before each CLK pulse, LSB first.
        procedure read_time40 (v : out std_logic_vector(39 downto 0)) is
        begin
            strobe("011");                               -- TIME READ
            strobe("001");                               -- REGISTER SHIFT
            for i in 0 to 39 loop
                if to_x01(DOUT) = '1' then
                    v(i) := '1';
                else
                    v(i) := '0';
                end if;
                clock_bit('0');
            end loop;
        end procedure read_time40;

        -- Time of the next DOUT / TP transition.
        procedure wait_dout_edge (t : out time) is
        begin
            wait until DOUT'event;
            t := now;
        end procedure wait_dout_edge;

        procedure wait_tp_edge (t : out time) is
        begin
            wait until TP'event;
            t := now;
        end procedure wait_tp_edge;

    begin

        -- --------------------------------------------------------------
        -- 1. Power-on time (the datasheet gives none; model default
        --    00-Jan-01 00:00:00, i.e. month 1, week 0, day 01, time 00:00:00).
        -- --------------------------------------------------------------
        wait for 1 us;
        read_time40(rd);
        check(rd = x"1001000000", "power-on time is month 1, day 01, 00:00:00");
        strobe("000");                                   -- back to REGISTER HOLD (1 Hz on DATA OUT)

        -- --------------------------------------------------------------
        -- 2. DATA OUT in REGISTER HOLD = 1 Hz (datasheet p.6).
        --    The 1 Hz square wave toggles every 0.5 s.
        -- --------------------------------------------------------------
        wait_dout_edge(t1);
        wait_dout_edge(t2);
        check(t2 - t1 = SECOND / 2, "DATA OUT toggles every 0.5 s (1 Hz square wave)");

        -- --------------------------------------------------------------
        -- 3. Seconds advance once per second. At 2.5 s there have been 2 ticks.
        -- --------------------------------------------------------------
        wait for SECOND * 5 / 2 - now;
        read_time40(rd);
        check(rd(7 downto 0) = x"02", "seconds advance: 2 ticks by 2.5 s");

        -- --------------------------------------------------------------
        -- 4. Serial TIME SET in 40-bit mode (C = 001 shift, then 010 set).
        --    In the 40-bit mode the year is not shifted or loaded (p.6).
        -- --------------------------------------------------------------
        strobe("001");                                   -- REGISTER SHIFT
        send_lsb_first(WANT40, 40);
        strobe("010");                                   -- TIME SET & COUNTER HOLD
        read_time40(rd);
        check(rd = WANT40, "40-bit TIME SET loads 12:34:56 day 25 wk 3 mo 7");

        -- --------------------------------------------------------------
        -- 5. The counter is held after TIME SET while no release command
        --    comes (p.7). Set again and send nothing for 2.1 s. The read
        --    that follows sends 011, which releases the hold, but no tick
        --    has occurred yet.
        -- --------------------------------------------------------------
        strobe("001");
        send_lsb_first(WANT40, 40);
        strobe("010");
        wait for SECOND * 21 / 10;                       -- 2.1 s, two ticks would occur
        read_time40(rd);
        check(rd = WANT40, "counter held after TIME SET (2.1 s, no ticks)");

        -- --------------------------------------------------------------
        -- 6. Release with one REGISTER HOLD (000), as the PC-1500 ROM does
        --    after TIME SET (ROM E59A: 010 then 000). The release also
        --    clears divider stages 14..9, so the next second boundary
        --    comes within 1 s. Wait 1.1 s: exactly one tick.
        -- --------------------------------------------------------------
        strobe("001");
        send_lsb_first(WANT40, 40);
        strobe("010");
        strobe("000");                                   -- release
        wait for SECOND * 11 / 10;
        read_time40(rd);
        check(rd(7 downto 0) = x"57", "counter released by 000: one tick after release");

        -- --------------------------------------------------------------
        -- 7. Serial command 0111 = TP 4096 Hz (serial table, p.6).
        --    Enter serial mode with C = 111, shift the nibble C0' first
        --    (C0'=1 C1'=1 C2'=1 C3'=0 for "0111"), latch with STB.
        --    TP 4096 Hz toggles every 4 XTAL periods = 160 ns.
        -- --------------------------------------------------------------
        strobe("111");                                   -- enter serial command mode
        send_lsb_first(NIB_0111, 4);
        strobe("111");                                   -- latch serial command 0111
        wait for 1 us;
        wait_tp_edge(t1);
        wait_tp_edge(t2);
        check(t2 - t1 = 4 * 2 * XTAL_HALF, "serial 0111 gives TP 4096 Hz (toggle every 160 ns)");

        -- --------------------------------------------------------------
        -- 8. Serial command 1000 = TP 1 s interval (p.8).
        --    Nibble "1000": C0'=0 C1'=0 C2'=0 C3'=1, so send 0,0,0,1.
        --    The output toggles every 0.5 s, so its period is 1 s.
        -- --------------------------------------------------------------
        strobe("111");
        send_lsb_first(NIB_1000, 4);
        strobe("111");
        wait for SECOND / 10;
        wait_tp_edge(t1);
        wait_tp_edge(t2);
        check(t2 - t1 = SECOND / 2, "interval 1 s: TP toggles every 0.5 s");

        -- --------------------------------------------------------------
        -- Summary
        -- --------------------------------------------------------------
        if nfail = 0 then
            report "ALL CHECKS PASSED" severity note;
        else
            report "CHECKS FAILED: " & integer'image(nfail) severity failure;
        end if;
        wait;
    end process stim;

end architecture sim;
