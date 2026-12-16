-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : SN74LS04 / rtl
-- File                : components/rtl/SN74LS04.vhd
-- Purpose             : Synthesisable model of the TI SN74LS04, hex inverter (TTL).
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- Y = not A. No supply input, no delays, no X handling.
-- Pins: 1A=1/1Y=2, 2A=3/2Y=4, 3A=5/3Y=6, 4A=9/4Y=8, 5A=11/5Y=10, 6A=13/6Y=12.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity SN74LS04 is
    port (
        A       : in  std_logic_vector(1 to 6);   -- inverter inputs
        Y       : out std_logic_vector(1 to 6)    -- inverter outputs
    );
end entity SN74LS04;

architecture rtl of SN74LS04 is
begin
    Y <= not A;
end architecture rtl;
