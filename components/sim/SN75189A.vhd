-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SN75189A / sim
-- File                : components/sim/SN75189A.vhd
-- Purpose             : ANALOG SIMULATION MODEL of one gate of the TI SN75189A quad
--                       RS-232 line receiver (inverting, with hysteresis).
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- VIN is the line voltage (real, volts). A first-order filter with time constant
-- TAU models the response-control capacitor (220 pF on every CE-158 receiver).
-- The filtered voltage is compared with the SN75189A thresholds:
--   above VT_POS (1.75-2.25 V in the data sheet) the output goes low,
--   below VT_NEG (0.75-1.25 V) the output goes high, in between it keeps its state.
-- An open input reads as 0 V, so the output is high (a data sheet property the
-- CE-158 firmware relies on: an open CTS/DSR/CD line reads as "not ready").
-- POWERED = '0' (VDD missing) drives the output low.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity SN75189A is
    generic (
        VT_POS : real := 2.0;
        VT_NEG : real := 1.0;
        TAU    : time := 1 us;       -- input filter (response control 220 pF)
        DT     : time := 100 ns;
        TPD    : time := 25 ns
    );
    port (
        POWERED : in  std_logic;
        VIN     : in  real;
        Y       : out std_logic
    );
end entity SN75189A;

architecture sim of SN75189A is
begin
    process
        variable v, k : real := 0.0;
        variable q    : std_logic := '1';
    begin
        k := real(DT / 1 ps) / real(TAU / 1 ps);
        loop
            if v > VT_POS then q := '0'; elsif v < VT_NEG then q := '1'; end if;
            if POWERED = '1' then Y <= q after TPD; else Y <= '0' after TPD; end if;
            if abs (VIN - v) > 1.0e-3 then
                v := v + (VIN - v) * k;
                wait on VIN, POWERED for DT;
            else
                v := VIN;
                wait on VIN, POWERED;
            end if;
        end loop;
    end process;
end architecture sim;
