-- SPDX-License-Identifier: GPL-3.0-or-later
-- TC50H001F: hex noninverting buffer. Synthesisable version of ../TC50H001F.vhd.
library ieee;
use ieee.std_logic_1164.all;

entity TC50H001F is
    port (
        i : in  std_logic_vector(5 downto 0);
        o : out std_logic_vector(5 downto 0)
    );
end entity TC50H001F;

architecture rtl of TC50H001F is
begin
    o <= i;
end architecture rtl;
