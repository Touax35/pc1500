-- SPDX-License-Identifier: GPL-3.0-or-later
-- KEYBOARD_sdl.vhd : the PC-1500 keyboard, worked from the host keyboard and
-- mouse of the SDL window (devices/pc1500/sdl/lcd_view.c). SIMULATION MODEL (not RTL).
--
-- Behaviour is the keyboard of the Sail emulator (sail-lh5801/src/c/
-- pc1500_keys.c, cpu_rts.c, pc1500_main.sail):
--   - Key matrix: 8 columns on LH5810 PA0-PA7, 8 returns on the CPU IN port.
--     A PA line that the LH5810 drives (strong '0' or '1') selects its
--     column. A pressed key in a selected column pulls its IN line low; the
--     board pull-ups give 'H' otherwise.
--   - ON/BREAK is not in the matrix: its level goes to LH5810 PB7.
--   - ALL RESET is a pulse on the board reset (CPU and LH5810).
-- Sail advances its tap queue on each IN port read. The pins do not show IN
-- reads, and while the ROM waits for a key it drives all PA lines and does
-- not change them. So here one tick of TAP_TICK counts as one scan: a tap
-- is down for 24 ticks while its column is driven, then up for 24 ticks
-- (KEYS_PRESS_SCANS and KEYS_RELEASE_SCANS of pc1500_keys.h). A tick counts
-- for the columns that were driven at any time during it, not only at its
-- end: a program that drives one column at a time (the CE-158 terminal menu,
-- a new column every 7.4 us) would otherwise be seen on the same column at
-- every tick, because 1 ms is a whole number of its scan cycles.
--
-- Link with lcd_view.c and SDL3 (tools/pc1500_sdl.sh). Needs the window of
-- LF8082GE architecture sdl.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- The C functions of lcd_view.c (GHDL VHPIDIRECT)
package kbd_view_pkg is
    -- IN port value for the selected columns (strobe bit n = PA n driven).
    -- count = 1 once per tap tick: the tap queue may advance.
    function kbd_scan(strobe : integer; count : integer) return integer;
    attribute foreign of kbd_scan : function is "VHPIDIRECT kbd_scan";

    -- Host events and the PC1500_TYPE script. ms is the simulated time.
    -- Returns bit 0: ON/BREAK level; bit 1: ALL RESET request (once).
    function kbd_poll(ms : integer) return integer;
    attribute foreign of kbd_poll : function is "VHPIDIRECT kbd_poll";
end package kbd_view_pkg;

package body kbd_view_pkg is
    function kbd_scan(strobe : integer; count : integer) return integer is
    begin
        assert false report "kbd_scan: VHPIDIRECT, link lcd_view.c" severity failure;
        return 255;
    end function;

    function kbd_poll(ms : integer) return integer is
    begin
        assert false report "kbd_poll: VHPIDIRECT, link lcd_view.c" severity failure;
        return 0;
    end function;
end package body kbd_view_pkg;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.kbd_view_pkg.all;

entity KEYBOARD is
    generic (
        POLL        : time := 100 us;    -- host keys are read at least this often
        TAP_TICK    : time := 1 ms;      -- one scan of the tap queue
        RESET_PULSE : time := 10 us      -- length of the ALL RESET pulse
    );
    port (
        PA        : in  std_logic_vector(7 downto 0);  -- LH5810 PA: column strobes
        KEY_IN    : out std_logic_vector(7 downto 0);  -- to CPU IN: '0' or 'Z'
        ON_KEY    : out std_logic;                     -- to LH5810 PB7: '1' while ON is down
        ALL_RESET : out std_logic                      -- '1' during the ALL RESET pulse
    );
end entity;

architecture sdl of KEYBOARD is
begin
    process
        variable next_tick : time := 0 ns;
        variable strobe, value, host : integer;
        variable seen : std_logic_vector(7 downto 0) := (others => '0');  -- columns driven in this tick
        variable seen_n : integer;
    begin
        KEY_IN    <= (others => 'Z');
        ON_KEY    <= '0';
        ALL_RESET <= '0';
        loop
            wait on PA for POLL;
            strobe := 0;
            for i in 7 downto 0 loop
                strobe := strobe * 2;
                if PA(i) = '0' or PA(i) = '1' then
                    strobe := strobe + 1;
                    seen(i) := '1';
                end if;
            end loop;
            if now >= next_tick then
                -- one scan of the tap queue with all the columns of this tick
                seen_n := 0;
                for i in 7 downto 0 loop
                    seen_n := seen_n * 2;
                    if seen(i) = '1' then seen_n := seen_n + 1; end if;
                end loop;
                value := kbd_scan(seen_n, 1);
                seen := (others => '0');
                next_tick := now + TAP_TICK;
            end if;

            host := kbd_poll(now / 1 ms);
            ON_KEY <= '1' when host mod 2 = 1 else '0';
            if (host / 2) mod 2 = 1 then
                report "KEYBOARD: ALL RESET at " & time'image(now);
                ALL_RESET <= '1', '0' after RESET_PULSE;
            end if;

            value := kbd_scan(strobe, 0);   -- the IN value for the lines driven now
            for i in 0 to 7 loop
                KEY_IN(i) <= 'Z' when (value / 2**i) mod 2 = 1 else '0';
            end loop;
        end loop;
    end process;
end architecture sdl;
