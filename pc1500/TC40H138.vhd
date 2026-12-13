-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H138 / rtl
-- File                : T5810/pc1500/TC40H138.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Toshiba TC40H138 3-to-8 decoder.
-- Documentation       : T5810/pc1500/doc/TC40H138.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : T5810/pc1500/tb/tb_chips.vhd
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
