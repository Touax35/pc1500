-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H139 / rtl
-- File                : T5810/pc1500/TC40H139.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Toshiba TC40H139 dual 2-to-4 decoder.
-- Documentation       : T5810/pc1500/doc/TC40H139.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : T5810/pc1500/tb/tb_chips.vhd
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
