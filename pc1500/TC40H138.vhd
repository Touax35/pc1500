----------------------------------------------------------------------------------
-- Component: TC40H138 (3-to-8 Line Decoder / Demultiplexer)
-- Description:
--   Behavioral model of a 3-to-8 decoder with active-low outputs.
--   Outputs are asserted LOW based on the binary input A.
--   Device is enabled only when:
--       G1   = '1'  (active high)
--       nG2A = '0'  (active low)
--       nG2B = '0'  (active low)
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H138 is
    port (
        A    : in  std_logic_vector(2 downto 0); -- चयन input (3-bit)
        G1   : in  std_logic;                    -- Enable (active high)
        nG2A : in  std_logic;                    -- Enable (active low)
        nG2B : in  std_logic;                    -- Enable (active low)
        Y    : out std_logic_vector(7 downto 0)  -- Outputs (active low)
    );
end entity TC40H138;

architecture rtl of TC40H138 is

    -- Internal enable signal (cleaner logic expression)
    signal en : std_logic;

begin

    -------------------------------------------------------------------------
    -- Enable logic
    -------------------------------------------------------------------------
    en <= G1 and (not nG2A) and (not nG2B);

    -------------------------------------------------------------------------
    -- Decoder logic (combinational)
    -------------------------------------------------------------------------
    process(all)
    begin
        -- Default: all outputs inactive (HIGH)
        y <= (others => '1');

        -- Only decode when enabled
        if en = '1' then
            -- Convert A to integer index and drive corresponding output LOW
            y(to_integer(unsigned(A))) <= '0';
        end if;
    end process;

end architecture rtl;