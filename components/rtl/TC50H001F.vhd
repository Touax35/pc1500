-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC50H001F / rtl
-- File                : components/rtl/TC50H001F.vhd
-- Purpose             : Synthesisable model of the Toshiba TC50H001F, hex
--                       non-inverting buffer.
-- Reference model     : components/sim/TC50H001F.vhd (same ports, same function)
-- Documentation       : components/doc/TC50H001F.md
--
-- Function : o(n) = i(n) for each of the six buffers. Pure wiring: no state, no
--            delay. The buffer exists on the board for drive strength, which has
--            no meaning in RTL.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC50H001F is
    port (
        i : in  std_logic_vector(5 downto 0);   -- buffer inputs
        o : out std_logic_vector(5 downto 0)    -- buffer outputs, o(n) follows i(n)
    );
end entity TC50H001F;

architecture rtl of TC50H001F is
begin
    o <= i;
end architecture rtl;
