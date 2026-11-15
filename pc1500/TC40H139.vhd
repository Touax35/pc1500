----------------------------------------------------------------------------------
-- Entity/architecture : TC40H139 / rtl
-- File                : T5810/pc1500/TC40H139.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H139P/F
--                       (C2MOS DUAL 2-to-4 line decoder / demultiplexer,
--                       active-low outputs).
--
-- IMPORTANT - THIS IS NOT SYNTHESISABLE RTL
-- ------------------------------------------
-- Behavioural simulation model. It reproduces the logic of the datasheet.
--   * No propagation delay is modelled (datasheet tpLH/tpHL are 30-48 ns at
--     5 V, 15 pF). All changes propagate in the same time step.
--   * Undefined inputs ('U', 'X', 'Z', 'W', '-') are handled explicitly: the
--     outputs go to 'X' and an error is reported. The datasheet does not
--     define these cases.
--
-- DATASHEET REFERENCE
-- ----------------------------------------------------------------------------
--   Toshiba "TC40H139P/F" C2MOS data sheet, file
--   Technical_Reference_Manuals/datasheet/TC40H139.PDF (scanned, 3 pages):
--     p.100  Description, pin connection, logic diagram, truth table
--     p.101  Maximum ratings, recommended operating conditions,
--            electrical and switching characteristics
--     p.102  Switching test circuit and waveform, typical graphs
--
-- WHAT THE CHIP IS
-- ----------------------------------------------------------------------------
--   Two independent 2-to-4 decoders in one package. Each decoder has its own
--   enable, two select inputs and four outputs. This model implements BOTH.
--   An earlier version modelled only one of the two halves.
--
-- TRUTH TABLE (datasheet p.100), reproduced by this model, for each half
-- ----------------------------------------------------------------------------
--   Enable  G (bar) active low: the decoder is enabled only when nG = '0'.
--   Select  B and A.  A is the least significant bit (index = B*2 + A).
--
--     nG  |  B  A  | Outputs (active low)
--     ----+--------+-------------------------
--      H  |  x  x  | Y0 Y1 Y2 Y3 = H H H H   (inhibited)
--      L  |  L  L  | Y0 = L, others H
--      L  |  L  H  | Y1 = L, others H
--      L  |  H  L  | Y2 = L, others H
--      L  |  H  H  | Y3 = L, others H
--
-- PORT CONVENTIONS
-- ----------------------------------------------------------------------------
--   Section 1 (datasheet pins 1G, 1A, 1B, 1Y0..1Y3):
--     nG1 : enable, active low. Decoder enabled only when nG1 = '0'.
--     A1  : select bit 0 (least significant).
--     B1  : select bit 1 (most significant).
--     Y1  : outputs, active low. Y1(n) = datasheet pin 1Yn.
--
--   Section 2 (datasheet pins 2G, 2A, 2B, 2Y0..2Y3): same as section 1,
--     with the suffix 2.
--
-- UNDEFINED INPUTS (this model's own choice, not from the datasheet)
-- ----------------------------------------------------------------------------
--   * If the enable of a section is undefined, that section's outputs are 'X'.
--   * If the enable is '0' and a select bit is undefined, that section's
--     outputs are 'X' and an error is reported. Index 0 is NOT selected.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;   -- std_logic and its resolution rules
use ieee.numeric_std.all;      -- unsigned type and to_integer conversion

entity TC40H139 is
    port (
        -- Section 1
        nG1 : in  std_logic;                    -- Enable, active low (datasheet 1G)
        A1  : in  std_logic;                    -- Select bit 0 (datasheet 1A)
        B1  : in  std_logic;                    -- Select bit 1 (datasheet 1B)
        Y1  : out std_logic_vector(3 downto 0); -- Outputs, active low: Y1(n) = 1Yn

        -- Section 2
        nG2 : in  std_logic;                    -- Enable, active low (datasheet 2G)
        A2  : in  std_logic;                    -- Select bit 0 (datasheet 2A)
        B2  : in  std_logic;                    -- Select bit 1 (datasheet 2B)
        Y2  : out std_logic_vector(3 downto 0)  -- Outputs, active low: Y2(n) = 2Yn
    );
end entity TC40H139;

architecture rtl of TC40H139 is

    -- Decode one section.
    --   nG : enable (active low)
    --   s1 : select bit 1 (B)     s0 : select bit 0 (A)
    -- Returns the four outputs, active low.
    -- If the enable or a select bit is undefined, returns all 'X' and reports
    -- an error. The 'X' case is kept inside this function so that both
    -- sections behave the same way.
    -- Converts a defined bit ('0' or '1') to 0 or 1. Only called after the
    -- bit has been checked to be defined.
    function bit_value (c : std_logic) return natural is
    begin
        if c = '1' then
            return 1;
        else
            return 0;
        end if;
    end function bit_value;

    function decode_section (nG : std_logic; s1 : std_logic; s0 : std_logic)
        return std_logic_vector is
        variable res : std_logic_vector(3 downto 0);
        variable idx : natural range 0 to 3;
    begin
        if nG = '1' then
            -- Inhibited: all outputs high.
            return "1111";
        elsif nG = '0' then
            if (s1 = '0' or s1 = '1') and (s0 = '0' or s0 = '1') then
                idx := bit_value(s1) * 2 + bit_value(s0);
                res := (others => '1');
                res(idx) := '0';
                return res;
            else
                assert false
                    report "TC40H139: undefined select input; section outputs set to X"
                    severity error;
                return "XXXX";
            end if;
        else
            -- Undefined enable.
            return "XXXX";
        end if;
    end function decode_section;

begin

    -------------------------------------------------------------------------
    -- Section 1 and section 2 decoders (concurrent).
    -- Each updates whenever its own enable or select inputs change.
    -------------------------------------------------------------------------
    Y1 <= decode_section(nG1, B1, A1);
    Y2 <= decode_section(nG2, B2, A2);

end architecture rtl;
