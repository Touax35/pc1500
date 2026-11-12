----------------------------------------------------------------------------------
-- Component: HM6116 Static RAM (2K x 8-bit)
-- Description:
--   Behavioral CMOS SRAM model (2048 x 8).
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity HM6116 is
    port (
        A   : in    std_logic_vector(10 downto 0);
        IO  : inout std_logic_vector(7 downto 0);
        CSn : in    std_logic;
        OEn : in    std_logic;
        RW  : in    std_logic  -- '0' = write, '1' = read
    );
end entity HM6116;

architecture rtl of HM6116 is

    -- Memory definition
    type ram_t is array (natural range <>) of std_logic_vector(7 downto 0);
    signal ram : ram_t(0 to 2047) := (others => (others => '0'));

    -- Internal signals
    signal addr      : natural range 0 to 2047;
    signal data_out  : std_logic_vector(7 downto 0);
    signal data_in   : std_logic_vector(7 downto 0);

begin

    addr <= to_integer(unsigned(A));
    data_in <= IO;

    -------------------------------------------------------------------------
    -- Write process
    -------------------------------------------------------------------------
    process(all)
    begin
        if CSn = '0' and RW = '0' then
            ram(addr) <= data_in;
        end if;
    end process;

    -------------------------------------------------------------------------
    -- Read path
    -------------------------------------------------------------------------
    data_out <= ram(addr);

    -------------------------------------------------------------------------
    -- Tri-state control
    -------------------------------------------------------------------------
    IO <= data_out when (CSn = '0' and RW = '1' and OEn = '0')
          else (others => 'Z');

end architecture rtl;