-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC50H001F / rtl
-- File                : T5810/pc1500/TC50H001F.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Toshiba TC50H001 hex buffer (noninverting).
-- Documentation       : T5810/pc1500/doc/TC50H001F.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : T5810/pc1500/tb/tb_chips.vhd
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
-- ieee.numeric_std is not used by this model (no arithmetic on the vectors).

entity TC50H001F is
    port (
        i : in  std_logic_vector(5 downto 0); -- Inputs A of buffers 1..6 (bit i = buffer i+1)
        o : out std_logic_vector(5 downto 0)  -- Outputs Y of buffers 1..6 (bit i = buffer i+1)
    );
end entity TC50H001F;

architecture rtl of TC50H001F is

begin

    -------------------------------------------------------------------------
    -- Noninverting buffer, applied bitwise to all six buffers.
    -- Concurrent assignment: updates whenever i changes.
    -------------------------------------------------------------------------
    o <= i;

end architecture rtl;
