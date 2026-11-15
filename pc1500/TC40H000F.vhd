----------------------------------------------------------------------------------
-- Entity/architecture : TC40H000F / rtl
-- File                : T5810/pc1500/TC40H000F.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H000P/F
--                       (C2MOS quad 2-input NAND gate, 4 independent gates).
--
-- IMPORTANT - THIS IS NOT SYNTHESISABLE RTL
-- ------------------------------------------
-- Behavioural simulation model. It reproduces the logic function of the
-- datasheet. It is not a description of transistor-level hardware.
--   * No propagation delay is modelled (datasheet tpLH/tpHL are 13-27 ns at
--     5 V, 15 pF). All changes propagate in the same time step.
--   * No output drive limits, input capacitance, or supply current is modelled.
--   * Undefined inputs ('U', 'X', 'Z', 'W', '-') propagate through the
--     operator as 'X' (the VHDL standard rules for 'and'/'not'). No assertion
--     is needed for a gate: its output is already undefined.
--
-- DATASHEET REFERENCE
-- ----------------------------------------------------------------------------
--   Toshiba "TC40H000P/F" C2MOS data sheet, file
--   Technical_Reference_Manuals/datasheet/TC40H000P.PDF (scanned, 3 pages):
--     p.47  Pin connection, maximum ratings, truth table, operating conditions
--     p.48  Electrical characteristics, switching characteristics, test circuit
--     p.49  Switching waveform and typical graphs
--
-- LOGIC FUNCTION (datasheet p.47, truth table)
-- ----------------------------------------------------------------------------
--     Each gate:  Y = NOT (A AND B)
--
--     A  B  |  Y
--     -------+---
--     L  L  |  H
--     H  L  |  H
--     L  H  |  H
--     H  H  |  L
--
-- NOTE ON THE NAME
-- ----------------------------------------------------------------------------
--   The entity name keeps the "F" suffix of the surface-mount package. The
--   datasheet covers both the DIP ("P") and the flat ("F") package. The
--   logic is the same for both.
--
--   An earlier version of this file implemented an AND gate (Y = A AND B).
--   That was a conformance error: the TC40H000 is a NAND gate.
--
-- PORT CONVENTIONS
-- ----------------------------------------------------------------------------
--   a : input vector, bit i is input A of gate i (datasheet pins 1A, 2A, 3A, 4A)
--   b : input vector, bit i is input B of gate i (datasheet pins 1B, 2B, 3B, 4B)
--   o : output vector, bit i is output Y of gate i (datasheet pins 1Y, 2Y, 3Y, 4Y)
--
--   The four gates are independent. Bit i of each vector belongs to gate i+1.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
-- ieee.numeric_std is not used by this model (no arithmetic on the vectors).

entity TC40H000F is
    port (
        a : in  std_logic_vector(3 downto 0); -- Input A of gates 1..4 (bit i = gate i+1)
        b : in  std_logic_vector(3 downto 0); -- Input B of gates 1..4 (bit i = gate i+1)
        o : out std_logic_vector(3 downto 0)  -- Output Y of gates 1..4: NOT (a AND b)
    );
end entity TC40H000F;

architecture rtl of TC40H000F is

begin

    -------------------------------------------------------------------------
    -- NAND function, applied bitwise to all four gates.
    -- Concurrent assignment: updates whenever a or b changes.
    -- Undefined inputs give 'X' on the affected output bits.
    -------------------------------------------------------------------------
    o <= not (a and b);

end architecture rtl;
