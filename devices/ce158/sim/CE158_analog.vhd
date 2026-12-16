-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- File      : devices/ce158/sim/CE158_analog.vhd
-- Purpose   : ANALOG SIMULATION MODELS of the CE-158 board circuits that are not
--             single chips. Voltages are VHDL `real` in volts, currents in mA.
-- Entities  : CE158_power   battery, charger, power switch, DC-DC converter H1750,
--                           TA78L005 regulator, low-battery detector
--             CE158_por     power-on reset (1 uF, 10 kohm, diode L1)
--             CE158_osc     153.6 kHz ceramic resonator oscillator (TC40H010 gate)
--             CE158_strobe  Centronics STROBE one-shot (0.01 uF, 1.5 kohm, 100 kohm,
--                           diode L1, SN74LS04 gate)
-- Documentation : devices/ce158/doc/CE158_connections.md, section "Analog part".
--
-- These are behavioural (first-order) models. Every value that is not printed on
-- the schematic is a generic, with the reason for its default in the document.
-- Integration is forward Euler with a fixed step DT; the fast circuits step only
-- while a node is still moving.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

----------------------------------------------------------------------------------
-- CE158_power
--   Battery: 4 x Ni-Cd AA in series. Open-circuit voltage per cell from the state
--   of charge (SOC, 0..1), piecewise linear: 1.00 V empty, 1.18 V at 10 %,
--   1.30 V at 90 %, 1.40 V full. Internal resistance R_INT for the pack.
--   Charger: the EA-21A adapter (V_ADAPTER, 0 = not plugged) charges the pack
--   through 100 ohm (1 W) and a 10D-1 diode, and also feeds the rail.
--   Rail: adapter, or the pack through the second 10D-1 diode, whichever is
--   higher; then diode 1588L1 to the main node (220 uF, 1 uF).
--   Low-battery detector (A937R, HZ3B, RV 220 kohm, transistor, 100 kohm to VCC):
--   LOWBAT = '1' when the main node is below LOWBAT_V (hysteresis LOWBAT_HYS).
--   It needs VCC (the pull-up goes to the PC-1500 supply).
--   Power switch and pass transistors B822 x 2: on when SW_ON = '1' and VCC is
--   present (the C2021 base is fed from VCC through 15 kohm; SW.4 grounds it).
--   Converter H1750 (blocking oscillator C945 / D794A, diodes 1588L2, 10 uF):
--   Vc+ and Vc- follow +/-(CONV_GAIN * Vin - V_D) with time constant TAU_ON.
--   Switched off, Vc+ decays with TAU_POS_OFF (regulator load) and Vc- with
--   TAU_NEG_OFF (12 kohm x 10 uF = 120 ms).
--   Regulator TA78L005AP from Vc+: VDD = min(VREG, Vc+ - VREG_DROP).
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_power is
    generic (
        DT          : time := 10 us;
        CAP_MAH     : real := 500.0;    -- AA Ni-Cd of the period
        SOC0        : real := 0.8;      -- state of charge at time 0
        R_INT       : real := 0.2;      -- pack internal resistance, ohm
        R_CHARGE    : real := 100.0;    -- "1W 100 ohm" on the schematic
        V_D         : real := 0.6;      -- silicon diode drop
        I_IDLE_MA   : real := 0.5;      -- detector and leakage
        I_RUN_MA    : real := 165.0;    -- manual: 0.80 W at 4.8 V (about 3 h from 500 mAh)
        CONV_GAIN   : real := 2.8;      -- H1750 ratio, set for the manual's +/-9.0 V at a 4.8 V pack
        TAU_ON      : time := 3 ms;
        TAU_POS_OFF : time := 10 ms;
        TAU_NEG_OFF : time := 120 ms;
        VREG        : real := 5.0;
        VREG_DROP   : real := 1.7;
        LOWBAT_V    : real := 3.2;      -- main node; about 4.4 V (1.1 V/cell) at the pack
        LOWBAT_HYS  : real := 0.05
    );
    port (
        V_ADAPTER : in  real;           -- EA-21A output, 0.0 = not plugged in
        VCC       : in  real;           -- PC-1500 supply on the 60-pin connector
        SW_ON     : in  std_logic;      -- power switch, '1' = ON
        SOC_FORCE : in  real;           -- >= 0: set the state of charge (pack swap)
        VBAT      : out real := 0.0;    -- pack terminal voltage
        VMAIN     : out real := 0.0;    -- after diode 1588L1
        I_CHG_MA  : out real := 0.0;    -- charging current into the pack
        SOC       : out real := 0.0;
        VC_POS    : out real := 0.0;    -- Vc+
        VC_NEG    : out real := 0.0;    -- Vc-
        VDD       : out real := 0.0;    -- regulated 5 V
        CONV_ON   : out std_logic := '0';
        LOWBAT    : out std_logic := '0'
    );
end entity CE158_power;

architecture sim of CE158_power is
    function cell_ocv (s : real) return real is
    begin
        if s <= 0.0 then return 1.00;
        elsif s < 0.1 then return 1.00 + (1.18 - 1.00) * s / 0.1;
        elsif s < 0.9 then return 1.18 + (1.30 - 1.18) * (s - 0.1) / 0.8;
        elsif s < 1.0 then return 1.30 + (1.40 - 1.30) * (s - 0.9) / 0.1;
        else return 1.40; end if;
    end function;
begin
    process
        constant DTS  : real := real(DT / 1 ns) * 1.0e-9;           -- seconds
        variable soc_v, last_force : real := -1.0;
        variable ocv, i_chg, i_load, i_bat, rail, vmain_v, vin : real;
        variable vcp, vcn, vbat_v, tgt : real := 0.0;
        variable sw_on_v : boolean;
        variable lowb  : std_logic := '0';
    begin
        soc_v := SOC0;
        loop
            if SOC_FORCE >= 0.0 and SOC_FORCE /= last_force then
                soc_v := SOC_FORCE;
            end if;
            last_force := SOC_FORCE;
            ocv := 4.0 * cell_ocv(soc_v);

            sw_on_v := SW_ON = '1' and VCC > 3.5;
            i_load := I_IDLE_MA;
            if sw_on_v then i_load := i_load + I_RUN_MA; end if;

            -- charging current (A) and supply of the load
            i_chg := (V_ADAPTER - V_D - ocv) / (R_CHARGE + R_INT);
            if i_chg < 0.0 then i_chg := 0.0; end if;
            if V_ADAPTER > ocv - V_D then
                rail  := V_ADAPTER;                       -- adapter feeds the load
                i_bat := i_chg * 1000.0;                  -- mA into the pack
            else
                rail  := ocv - V_D - i_load * 1.0e-3 * R_INT;
                i_bat := i_chg * 1000.0 - i_load;
            end if;
            vbat_v := ocv + i_bat * 1.0e-3 * R_INT;
            soc_v  := soc_v + i_bat * DTS / 3600.0 / CAP_MAH;
            if soc_v > 1.0 then soc_v := 1.0; elsif soc_v < 0.0 then soc_v := 0.0; end if;

            vmain_v := rail - V_D;
            if vmain_v < 0.0 then vmain_v := 0.0; end if;

            -- low-battery detector
            if vmain_v < LOWBAT_V then lowb := '1';
            elsif vmain_v > LOWBAT_V + LOWBAT_HYS then lowb := '0'; end if;

            -- converter
            if sw_on_v and vmain_v > 2.0 then
                vin := vmain_v - 0.2;                     -- B822 saturation + 0.56 ohm
                tgt := CONV_GAIN * vin - V_D;
                if tgt < 0.0 then tgt := 0.0; end if;
                vcp := vcp + (tgt - vcp) * DTS / (real(TAU_ON / 1 ns) * 1.0e-9);
                vcn := vcn + (-tgt - vcn) * DTS / (real(TAU_ON / 1 ns) * 1.0e-9);
            else
                vcp := vcp - vcp * DTS / (real(TAU_POS_OFF / 1 ns) * 1.0e-9);
                vcn := vcn - vcn * DTS / (real(TAU_NEG_OFF / 1 ns) * 1.0e-9);
            end if;

            VBAT     <= vbat_v;
            VMAIN    <= vmain_v;
            I_CHG_MA <= i_chg * 1000.0;
            SOC      <= soc_v;
            VC_POS   <= vcp;
            VC_NEG   <= vcn;
            if vcp - VREG_DROP > VREG then VDD <= VREG;
            elsif vcp - VREG_DROP > 0.0 then VDD <= vcp - VREG_DROP;
            else VDD <= 0.0; end if;
            if sw_on_v then CONV_ON <= '1'; else CONV_ON <= '0'; end if;
            if VCC > 3.5 then LOWBAT <= lowb; else LOWBAT <= '0'; end if;
            wait for DT;
        end loop;
    end process;
end architecture sim;

----------------------------------------------------------------------------------
-- CE158_por
--   1 uF from VCC to node N, 10 kohm from N to GND, diode L1 across the resistor
--   (it clamps N to -V_D when VCC falls, so the capacitor discharges at once).
--   N goes to the LH5811 RESET pin (active high): at power-on N follows VCC and
--   then decays with tau = R C = 10 ms. RESET = '1' while N > VCC / 2, and while
--   VCC itself is below 2 V.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_por is
    generic (
        R   : real := 10.0e3;
        C   : real := 1.0e-6;
        V_D : real := 0.6;
        DT  : time := 20 us
    );
    port (
        VCC   : in  real;
        VN    : out real := 0.0;
        RESET : out std_logic := '1'
    );
end entity CE158_por;

architecture sim of CE158_por is
begin
    process
        constant DTS : real := real(DT / 1 ns) * 1.0e-9;
        variable vn_v, vcc_prev : real := 0.0;
    begin
        loop
            vn_v := vn_v + (VCC - vcc_prev) - vn_v * DTS / (R * C);
            vcc_prev := VCC;
            if vn_v < -V_D then vn_v := -V_D; end if;
            VN <= vn_v;
            if VCC < 2.0 or vn_v > 0.5 * VCC then RESET <= '1'; else RESET <= '0'; end if;
            if abs (vn_v) > 1.0e-3 then
                wait on VCC for DT;
            else
                wait on VCC;
            end if;
        end loop;
    end process;
end architecture sim;

----------------------------------------------------------------------------------
-- CE158_osc
--   NAND gate 1 of a TC40H010 (pins 1, 2, 13 -> 12) with the EFM 153.6 kHz
--   ceramic resonator, 4.7 Mohm feedback, 3.3 kohm and 2 x 37 pF. Pins 2 and 13
--   come from the power switch (pin 2 of the switch, label "TC40H010P 2,13 pin"),
--   so the oscillator runs only when the switch is ON.
--   Model: Y = '1' (static NAND output) while EN = '0'. When EN rises, Y starts
--   to toggle at F_OSC after the start-up time T_START.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_osc is
    generic (
        F_OSC   : real := 153.6e3;
        T_START : time := 1 ms
    );
    port (
        EN : in  std_logic;
        Y  : out std_logic := '1'
    );
end entity CE158_osc;

architecture sim of CE158_osc is
begin
    process
        constant HALF : time := integer(1.0e12 / (2.0 * F_OSC)) * 1 ps;
        variable q    : std_logic := '1';
    begin
        loop
            q := '1';
            Y <= '1';
            if EN /= '1' then
                wait until EN = '1';
            end if;
            wait until EN /= '1' for T_START;
            while EN = '1' loop
                q := not q;
                Y <= q;
                wait until EN /= '1' for HALF;
            end loop;
        end loop;
    end process;
end architecture sim;

----------------------------------------------------------------------------------
-- CE158_strobe
--   PC6 (CMOS output, VCC level) -> diode L1 -> node B (100 kohm to GND)
--   -> 0.01 uF -> node A (1.5 kohm to GND) -> SN74LS04 input; the inverter output
--   is the Centronics STROBE_n (DB-25(B) pin 1).
--   A rising PC6 lifts B to VCC - V_D at once; the step passes through the
--   capacitor to A and decays with 1.5 kohm x 0.01 uF = 15 us. STROBE_n is low
--   while V(A) plus the TTL input bias (I_IL x 1.5 kohm) is above VT_LS.
--   A falling PC6 blocks the diode: B decays through 100 kohm and A goes slightly
--   negative, so no second pulse. Pulse width about 25 us.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity CE158_strobe is
    generic (
        RA    : real := 1.5e3;
        RB    : real := 100.0e3;
        C     : real := 0.01e-6;
        V_D   : real := 0.6;
        I_IL  : real := 0.36e-3;      -- LS input current out of the pin when low
        VT_LS : real := 1.3;          -- LS TTL input threshold
        DT    : time := 250 ns;
        TPD   : time := 10 ns
    );
    port (
        PC6      : in  std_logic;
        VCC      : in  real;
        POWERED  : in  std_logic;     -- SN74LS04 supply present
        VA       : out real := 0.0;
        STROBE_n : out std_logic := '1'
    );
end entity CE158_strobe;

architecture sim of CE158_strobe is
begin
    process
        constant DTS : real := real(DT / 1 ns) * 1.0e-9;
        variable va_v, vb_v, vb_new : real := 0.0;
        variable va_in : real;
    begin
        loop
            if To_X01(PC6) = '1' then
                vb_new := VCC - V_D;                         -- diode conducts
                va_v := va_v + (vb_new - vb_v) - va_v * DTS / (RA * C);
                vb_v := vb_new;
            else
                vb_v := vb_v - vb_v * DTS / ((RA + RB) * C); -- diode blocks
                va_v := -vb_v * RA / RB;
            end if;
            if va_v < -V_D then va_v := -V_D; end if;        -- LS input clamp diode
            va_in := va_v + I_IL * RA;
            VA <= va_in;
            if POWERED /= '1' then
                STROBE_n <= '0' after TPD;
            elsif va_in > VT_LS then
                STROBE_n <= '0' after TPD;
            else
                STROBE_n <= '1' after TPD;
            end if;
            if abs (va_v) > 1.0e-3 or (To_X01(PC6) = '0' and abs (vb_v) > 1.0e-3) then
                wait on PC6 for DT;
            else
                wait on PC6, POWERED;
            end if;
        end loop;
    end process;
end architecture sim;
