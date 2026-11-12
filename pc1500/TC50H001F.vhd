----------------------------------------------------------------------------------
-- Component: TC50H001F (Hex Inverter)
-- Description:
--   Behavioral model of a 6-bit inverter.
--   Each bit of input vector 'i' is inverted and driven to output 'o'.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC50H001F is
    port (
        i : in  std_logic_vector(5 downto 0); -- Input vector
        o : out std_logic_vector(5 downto 0)  -- Output vector (NOT i)
    );
end entity TC50H001F;

architecture rtl of TC50H001F is

begin

    -------------------------------------------------------------------------
    -- Combinational inversion logic
    -------------------------------------------------------------------------
    o <= not i;

end architecture rtl;
