-- SPDX-License-Identifier: GPL-3.0-or-later
-- TC5514: 1K x 4 static RAM. Synthesisable version of ../TC5514.vhd.
-- Same changes as rtl/HM6116.vhd: synchronous write on clk, split data bus
-- (DI, DO, DOE), no undefined-address or tAW checks. DOE = '1' when
-- CSn = '0' and RW = '1'.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity TC5514 is
    port (
        clk : in  std_logic;
        A   : in  std_logic_vector(9 downto 0);
        DI  : in  std_logic_vector(3 downto 0);
        DO  : out std_logic_vector(3 downto 0);
        DOE : out std_logic;
        CSn : in  std_logic;
        RW  : in  std_logic
    );
end entity TC5514;

architecture rtl of TC5514 is
    type ram_t is array (0 to 1023) of std_logic_vector(3 downto 0);
    signal ram : ram_t := (others => (others => '0'));
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if CSn = '0' and RW = '0' then
                ram(to_integer(unsigned(A))) <= DI;
            end if;
        end if;
    end process;

    DO  <= ram(to_integer(unsigned(A)));
    DOE <= '1' when (CSn = '0' and RW = '1') else '0';
end architecture rtl;
