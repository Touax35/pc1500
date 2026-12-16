-- SPDX-License-Identifier: GPL-3.0-or-later
-- LF8082GE, architecture sdl: the glass model of LF8082GE.vhd, drawn in an
-- SDL3 window by devices/pc1500/sdl/lcd_view.c. The look is the LCD of the Sail
-- emulator (sail-lh5801/src/c/pc1500_view.c).
--
-- Analyse LF8082GE.vhd first, then this file. Link with lcd_view.c and SDL3
-- (tools/pc1500_sdl.sh does both). A closed window ends the simulation.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.LF8082GE_pkg.all;

-- The C functions of lcd_view.c (GHDL VHPIDIRECT)
package lcd_view_pkg is
    -- The picture as the C side takes it: 160 int32 values, one byte each
    type view_image_t is array (0 to 159) of integer;

    -- Draw the picture and handle the window's events. ms is the simulated
    -- time in milliseconds, shown in the title. Returns 1 when the window was
    -- closed, -1 when SDL cannot open a window, else 0.
    function lcd_view_update(img : view_image_t; ms : integer) return integer;
    attribute foreign of lcd_view_update : function is "VHPIDIRECT lcd_view_update";
end package lcd_view_pkg;

package body lcd_view_pkg is
    function lcd_view_update(img : view_image_t; ms : integer) return integer is
    begin
        assert false report "lcd_view_update: VHPIDIRECT, link lcd_view.c" severity failure;
        return -1;
    end function;
end package body lcd_view_pkg;

use work.lcd_view_pkg.all;

architecture sdl of LF8082GE is
    signal image : glass_t := (others => 0);
begin
    scan : process
        variable g : glass_t := (others => 0);
    begin
        glass_scan(H, DP1_S, DP2_S, DP3_S, DP4_S, g, SETTLE);
        image <= g;
    end process;

    view : process
        variable v : view_image_t;
        variable r : integer;
    begin
        for i in v'range loop
            v(i) := image(i);
        end loop;
        r := lcd_view_update(v, now / 1 ms);
        if r = 1 then
            report "LF8082GE: the window was closed at " & time'image(now);
            std.env.finish;
        elsif r < 0 then
            report "LF8082GE: no SDL window; the glass model goes on without it"
                severity warning;
            wait;
        end if;
        wait on image for REFRESH;
    end process;
end architecture sdl;
