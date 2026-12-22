-- SPDX-License-Identifier: GPL-3.0-or-later
-- iec_check: watches the lines of the serial bus and reports each broken time limit of VC-8
-- (requirement VC-62). It follows the protocol from the lines only. SPEED as in vc_iec.vhd.
library ieee;
use ieee.std_logic_1164.all;

entity iec_check is
    generic (SPEED : positive := 1);
    port (atn, ck, dt, reset : in std_logic; bad : out natural := 0; bytes : out natural := 0);
end entity;

architecture sim of iec_check is
begin
    process
        constant U : time := 1 us / SPEED;
        constant J : time := 1 us;                         -- synchronisers and rounding, not scaled
        variable nbad, nbytes : natural := 0;
        variable t0, t1 : time;
        variable restart, eoi, fell : boolean := false;
        procedure lim (ok : boolean; name : string; t : time) is
        begin
            if not ok then
                nbad := nbad + 1; bad <= nbad;
                report "FAIL: bus time " & name & " = " & time'image(t * SPEED) severity warning;
            end if;
        end procedure;
        -- wait for a level of CLK or DATA, or for a change of ATN
        procedure w (signal x : in std_logic; v : std_logic) is
        begin
            if not restart and x /= v then
                wait until x = v or atn'event or reset = '0';
                if x /= v or atn'event or reset = '0' then restart := true; end if;
            end if;
        end procedure;
    begin
        wait for 1 ns;
        loop
            restart := false; eoi := false;
            if reset = '0' then wait until reset = '1'; end if;
            if fell and atn = '0' then                     -- Tat
                t0 := now;
                if dt = '1' then wait until dt = '0' or atn = '1' for 1001 * U; end if;
                if dt = '1' then report "bus: no device" severity note; wait until atn = '1'; restart := true; end if;
            end if;
            t0 := 0 ns;
            while not restart loop
                w(ck, '0'); w(ck, '1');                    -- the talker is ready
                -- after the last byte the talker releases CLK. This is not the start of a byte
                if not restart and t0 > 0 ns and not eoi then lim(now - t0 + J >= 100 * U, "Tbb", now - t0); end if;
                w(dt, '1'); t0 := now; eoi := false;       -- the listener is ready
                if not restart then
                    wait until ck = '0' or dt = '0' or atn'event or reset = '0';
                    if atn'event or reset = '0' then restart := true;
                    elsif dt = '0' and ck = '1' then       -- answer to the last byte signal
                        lim(now - t0 + J >= 200 * U, "Tye", now - t0); t1 := now; eoi := true;
                        w(dt, '1'); if not restart then lim(now - t1 + J >= 60 * U, "Tei", now - t1); end if;
                        t0 := now; w(ck, '0');
                    end if;
                    if not restart then lim(now - t0 <= 200 * U, "Tne", now - t0); end if;
                end if;
                for i in 0 to 7 loop
                    t0 := now; w(ck, '1');
                    if not restart then
                        lim(now - t0 + J >= 20 * U, "Ts", now - t0);
                        lim(dt'last_event + J >= 20 * U, "Ts (data)", dt'last_event);
                    end if;
                    t0 := now; w(ck, '0');
                    if not restart then
                        lim(now - t0 + J >= 20 * U, "Tv", now - t0);
                        -- VC-6: DATA can change at the same time as CLK, not before it
                        lim(dt'last_event = 0 ns or dt'last_event + J >= 20 * U, "Tv (data)", dt'last_event);
                    end if;
                end loop;
                if not restart then                        -- confirmation
                    t0 := now; wait for 3 * U;
                    if dt = '1' then w(dt, '0'); end if;
                    if not restart then
                        lim(now - t0 <= 1000 * U, "Tf", now - t0);
                        nbytes := nbytes + 1; bytes <= nbytes; t0 := now;
                    end if;
                end if;
            end loop;
            fell := atn'event and atn = '0';
            wait for 0 ns;
        end loop;
    end process;
end architecture;
