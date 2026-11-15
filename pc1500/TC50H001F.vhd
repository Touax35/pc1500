----------------------------------------------------------------------------------
-- Entity/architecture : TC50H001F / rtl
-- File                : T5810/pc1500/TC50H001F.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC50H001P/F
--                       (C2MOS hex buffer/converter, NONINVERTING type).
--
-- IMPORTANT - THIS IS NOT SYNTHESISABLE RTL
-- ------------------------------------------
-- Behavioural simulation model. It reproduces the logic of the datasheet.
--   * No propagation delay is modelled (datasheet tpLH/tpHL are 14-27 ns at
--     5 V, 50 pF). All changes propagate in the same time step.
--   * The "converter" function of the part (input levels up to 18 V, output
--     at VDD) is NOT modelled. The model uses std_logic levels only.
--   * Undefined inputs ('U', 'X', 'Z', 'W', '-') pass through as 'X'.
--
-- DATASHEET REFERENCE
-- ----------------------------------------------------------------------------
--   Toshiba "TC50H000P/F, TC50H001P/F" C2MOS data sheet, file
--   Technical_Reference_Manuals/datasheet/TC50H001F.pdf (scanned, 3 pages):
--     p.214  Description, pin connection, maximum ratings, recommended
--            operating conditions (input voltage up to 18 V for the converter)
--     p.215  Electrical characteristics, switching characteristics, test circuit
--     p.216  Typical graphs
--
-- WHICH PART THIS IS
-- ----------------------------------------------------------------------------
--   The datasheet covers two parts in one document:
--     TC50H000 : hex buffer/converter, INVERTING type    (Y = NOT A)
--     TC50H001 : hex buffer/converter, NONINVERTING type (Y = A)
--   This model is the TC50H001 (noninverting). The entity name keeps the "F"
--   suffix of the surface-mount package.
--
--   An earlier version of this file implemented an inverter (Y = NOT A).
--   That was a conformance error: the inverting part is the TC50H000.
--
-- LOGIC FUNCTION (datasheet p.214, pin connection)
-- ----------------------------------------------------------------------------
--     Each of the six buffers:  Y = A
--
-- PORT CONVENTIONS
-- ----------------------------------------------------------------------------
--   i : 6 inputs. Bit i is input A of buffer i+1 (datasheet pins 1A..6A).
--   o : 6 outputs. Bit i is output Y of buffer i+1 (datasheet pins 1Y..6Y).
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
