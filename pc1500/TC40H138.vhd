----------------------------------------------------------------------------------
-- Entity/architecture : TC40H138 / rtl
-- File                : T5810/pc1500/TC40H138.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H138P/F
--                       (C2MOS 3-to-8 line decoder / demultiplexer, active-low
--                       outputs).
--
-- IMPORTANT - THIS IS NOT SYNTHESISABLE RTL
-- ------------------------------------------
-- Behavioural simulation model. It reproduces the logic of the datasheet.
--   * No propagation delay is modelled (datasheet tpLH/tpHL are 35-60 ns at
--     5 V, 15 pF). All changes propagate in the same time step.
--   * Undefined inputs ('U', 'X', 'Z', 'W', '-') are handled explicitly:
--     the outputs go to 'X' and an error is reported. The datasheet does not
--     define these cases.
--
-- DATASHEET REFERENCE
-- ----------------------------------------------------------------------------
--   Toshiba "TC40H138P/F" C2MOS data sheet, file
--   Technical_Reference_Manuals/datasheet/TC40H138P.pdf (scanned, 4 pages):
--     p.96  Description, pin connection, logic diagram
--     p.97  Maximum ratings, recommended operating conditions, truth table,
--           electrical characteristics
--     p.98  Switching characteristics, test circuit and waveform
--     p.99  Typical graphs
--
-- TRUTH TABLE (datasheet p.97), reproduced by this model
-- ----------------------------------------------------------------------------
--   Enable inputs:   G1 (active high), G2A and G2B (both active low).
--   The decoder is enabled only when  G1 = '1'  AND  G2A = '0'  AND  G2B = '0'.
--   When it is not enabled, all eight outputs are HIGH (inactive).
--
--   Select inputs:   A (bit 0, least significant), B (bit 1), C (bit 2).
--   When enabled, output Yn goes LOW, where n = C*4 + B*2 + A.
--
--     G1  G2A G2B | C B A | Outputs
--     ------------+-------+------------------------------
--      x   x   H  | x x x | all H       (G2B high inhibits)
--      x   H   x  | x x x | all H       (G2A high inhibits)
--      L   x   x  | x x x | all H       (G1 low inhibits)
--      H   L   L  | L L L | Y0 = L, others H
--      H   L   L  | L L H | Y1 = L, others H   (A = H)
--      ...                    (one output LOW for each code 0..7)
--
-- PORT CONVENTIONS
-- ----------------------------------------------------------------------------
--   A  : 3-bit select vector. A(0) = datasheet pin A (LSB),
--        A(1) = pin B, A(2) = pin C (MSB). The vector index is the output number.
--   G1 : enable, active high.        Datasheet pin G1.
--   nG2A : enable, active low.       Datasheet pin G2A (bar).
--   nG2B : enable, active low.       Datasheet pin G2B (bar).
--   Y  : 8 outputs, active low. Y(n) = datasheet pin Yn (bar).
--
-- UNDEFINED INPUTS (this model's own choice, not from the datasheet)
-- ----------------------------------------------------------------------------
--   * If the enable is undefined (not '0' and not '1'), all outputs are 'X'.
--   * If the enable is '1' and any select bit is undefined, all outputs are 'X'
--     and an error is reported. Index 0 is NOT selected by default.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
use ieee.numeric_std.all;      -- unsigned type and to_integer conversion

entity TC40H138 is
    port (
        A    : in  std_logic_vector(2 downto 0); -- Select: A(0)=pin A, A(1)=pin B, A(2)=pin C
        G1   : in  std_logic;                    -- Enable, active high
        nG2A : in  std_logic;                    -- Enable, active low  (datasheet G2A)
        nG2B : in  std_logic;                    -- Enable, active low  (datasheet G2B)
        Y    : out std_logic_vector(7 downto 0)  -- Outputs, active low: Y(n) = Yn
    );
end entity TC40H138;

architecture rtl of TC40H138 is

    -- Enable: TRUE only when G1 = '1' and both G2 inputs are '0'.
    -- An undefined input gives an undefined enable ('X'), which is handled below.
    signal en : std_logic;

    -- True when all three select bits are defined ('0' or '1').
    function is_known (v : std_logic_vector) return boolean is
    begin
        for i in v'range loop
            if v(i) /= '0' and v(i) /= '1' then
                return false;
            end if;
        end loop;
        return true;
    end function is_known;

begin

    -------------------------------------------------------------------------
    -- Enable logic (concurrent).
    -- G1 low forces en = '0' regardless of the G2 inputs.
    -------------------------------------------------------------------------
    en <= G1 and (not nG2A) and (not nG2B);

    -------------------------------------------------------------------------
    -- Decoder logic (combinational).
    -- Runs when any input changes. Three cases:
    --   en = '0'       : all outputs H (inhibited)
    --   en = '1'       : one output L, selected by A (if A is defined)
    --   anything else  : all outputs X (undefined enable or select)
    -------------------------------------------------------------------------
    decode_proc : process(en, A)
    begin
        if en = '0' then
            Y <= (others => '1');
        elsif en = '1' then
            if is_known(A) then
                Y <= (others => '1');
                Y(to_integer(unsigned(A))) <= '0';
            else
                assert false
                    report "TC40H138: undefined select input (A contains U/X/Z/W/-); outputs set to X"
                    severity error;
                Y <= (others => 'X');
            end if;
        else
            Y <= (others => 'X');
        end if;
    end process decode_proc;

end architecture rtl;
