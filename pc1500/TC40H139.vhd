----------------------------------------------------------------------------------
-- Component: TC40H139 (2-to-4 Line Decoder / Demultiplexer)
-- Description:
--   Behavioral model of a 2-to-4 decoder with active-low outputs.
--   Outputs are asserted LOW based on the binary input A.
--   Device is enabled only when:
--       nG = '0' (active low enable)
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H139 is
    port (
        A   : in  std_logic_vector(1 downto 0); -- Selection input (2-bit)
        nG  : in  std_logic;                    -- Enable (active low)
        Y   : out std_logic_vector(3 downto 0)  -- Outputs (active low)
    );
end entity TC40H139;

architecture rtl of TC40H139 is

    -- Internal enable signal
    signal en : std_logic;

begin

    -------------------------------------------------------------------------
    -- Enable logic
    -------------------------------------------------------------------------
    en <= not nG;

    -------------------------------------------------------------------------
    -- Decoder logic (combinational)
    -------------------------------------------------------------------------
    process(all)
    begin
        -- Default: all outputs inactive (HIGH)
        y <= (others => '1');

        -- Decode only when enabled
        if en = '1' then
            -- Select output line based on input A
            y(to_integer(unsigned(A))) <= '0';
        end if;
    end process;

end architecture rtl;
