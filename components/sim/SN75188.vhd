-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SN75188 / sim
-- File                : components/sim/SN75188.vhd
-- Purpose             : ANALOG SIMULATION MODEL of one gate of the TI SN75188 quad
--                       RS-232 line driver (2-input NAND; gate 1 is an inverter:
--                       tie B to '1').
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- Voltages are VHDL `real`, in volts. The gate is supplied from VCC_POS / VCC_NEG
-- (on the CE-158: Vc+ and Vc- of the H1750 converter).
--   Output high = VCC_POS - V_HEAD, output low = VCC_NEG + V_HEAD (open circuit).
--   The output resistance R_OUT (about 300 ohm, the short-circuit current limit
--   of the data sheet: 10 mA at 3 V) forms a divider with the line load R_LOAD
--   (3-7 kohm for an RS-232 receiver; set R_LOAD to 1.0e9 for an open line).
--   The output slews as a first-order lag with time constant TAU.
-- Without a supply (VCC_POS < 1 V) the output goes to 0 V.
-- The process steps by DT only while the output is still moving; then it waits
-- for an input event, so a quiet line costs nothing.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity SN75188 is
    generic (
        V_HEAD : real := 1.5;        -- headroom to each rail, V
        R_OUT  : real := 300.0;      -- ohm
        R_LOAD : real := 5.0e3;      -- ohm, line load at the far end
        TAU    : time := 300 ns;     -- output slew time constant
        DT     : time := 50 ns       -- integration step
    );
    port (
        A, B    : in  std_logic;
        VCC_POS : in  real;
        VCC_NEG : in  real;
        VOUT    : out real := 0.0
    );
end entity SN75188;

architecture sim of SN75188 is
begin
    process
        variable v, target, k : real := 0.0;
        variable nand_out     : std_logic;
    begin
        k := real(DT / 1 ps) / real(TAU / 1 ps);
        loop
            nand_out := not (To_X01(A) and To_X01(B));
            if VCC_POS < 1.0 then
                target := 0.0;
            elsif nand_out = '1' then
                target := (VCC_POS - V_HEAD) * R_LOAD / (R_LOAD + R_OUT);
            else
                target := (VCC_NEG + V_HEAD) * R_LOAD / (R_LOAD + R_OUT);
            end if;
            if abs (target - v) > 1.0e-3 then
                v := v + (target - v) * k;
                VOUT <= v;
                wait on A, B, VCC_POS, VCC_NEG for DT;
            else
                v := target;
                VOUT <= v;
                wait on A, B, VCC_POS, VCC_NEG;
            end if;
        end loop;
    end process;
end architecture sim;
