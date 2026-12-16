-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entities  : CE158_osc, CE158_strobe (rtl)
-- File      : devices/ce158/rtl/CE158_clk.vhd
-- Purpose   : Synthesisable versions of the oscillator and the STROBE one-shot of
--             devices/ce158/sim/CE158_analog.vhd. Both count clk.
----------------------------------------------------------------------------------

----------------------------------------------------------------------------------
-- CE158_osc
--   The 153.6 kHz ceramic resonator on TC40H010 gate 1, buffered by TC40H027
--   gate 2. TICK is a one-clk pulse at F_OSC on average: an accumulator adds
--   F_OSC at each clk and takes CLK_HZ away when it overflows. So the mean
--   frequency is exact and each period is within one clk of 1 / F_OSC.
--   Differences from the simulation model: no power switch (the RTL is always
--   on) and no start-up time.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_osc is
    generic (
        CLK_HZ : positive := 100_000_000;
        F_OSC  : positive := 153_600
    );
    port (
        clk   : in  std_logic;
        RESET : in  std_logic;
        TICK  : out std_logic
    );
end entity CE158_osc;

architecture rtl of CE158_osc is
    signal acc : natural range 0 to CLK_HZ - 1 := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            TICK <= '0';
            if RESET = '1' then
                acc <= 0;
            elsif acc >= CLK_HZ - F_OSC then
                acc  <= acc + F_OSC - CLK_HZ;
                TICK <= '1';
            else
                acc <= acc + F_OSC;
            end if;
        end if;
    end process;
end architecture rtl;

----------------------------------------------------------------------------------
-- CE158_strobe
--   PC6 -> diode -> 0.01 uF -> SN74LS04 -> STROBE_n. A rising PC6 gives a low
--   pulse on STROBE_n; a falling PC6 gives none. The simulation model gives a
--   pulse of about 21 us (RC 15 us plus the TTL threshold). Here a counter holds
--   STROBE_n low for PULSE_NS after a rising PC6. A new rising edge during the
--   pulse starts it again.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_strobe is
    generic (
        CLK_HZ   : positive := 100_000_000;
        PULSE_NS : positive := 21_000
    );
    port (
        clk      : in  std_logic;
        PC6      : in  std_logic;
        STROBE_n : out std_logic
    );
end entity CE158_strobe;

architecture rtl of CE158_strobe is
    -- clk cycles in the pulse, computed without overflow for CLK_HZ up to 2**31
    constant N : positive := (CLK_HZ / 1_000_000) * PULSE_NS / 1000;
    signal cnt  : natural range 0 to N := 0;
    signal pc6d : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            pc6d <= PC6;
            if pc6d = '0' and PC6 = '1' then
                cnt <= N;
            elsif cnt /= 0 then
                cnt <= cnt - 1;
            end if;
        end if;
    end process;
    STROBE_n <= '0' when cnt /= 0 else '1';
end architecture rtl;
