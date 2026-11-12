----------------------------------------------------------------------------------
-- Component: TC40H000F (Quad 2-Input AND Gate)
-- Description:
--   Behavioral model of a 4-bit wide AND gate.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC40H000F is
    port (
        a : in  std_logic_vector(3 downto 0); -- Input vector A
        b : in  std_logic_vector(3 downto 0); -- Input vector B
        o : out std_logic_vector(3 downto 0)  -- Output vector (A AND B)
    );
end entity TC40H000F;

architecture rtl of TC40H000F is

begin

    -------------------------------------------------------------------------
    -- Performs bitwise AND between input vectors
    -------------------------------------------------------------------------
    o <= a and b;

end architecture rtl;