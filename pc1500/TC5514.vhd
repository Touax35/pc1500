----------------------------------------------------------------------------------
-- Component: TC5514 Static RAM (1K x 4-bit)
-- Description:
--   Behavioral CMOS SRAM model (1024 x 4).
--   Features a 10-bit address bus and a 4-bit bidirectional data bus.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TC5514 is
    port (
        A   : in    std_logic_vector(9 downto 0); -- Address bus (1024 locations)
        IO  : inout std_logic_vector(3 downto 0); -- Data bus (bidirectional)
        CSn : in    std_logic;                    -- Chip select (active low)
        OEn : in    std_logic;                    -- Output enable (active low)
        RW  : in    std_logic                     -- '0' = write, '1' = read
    );
end entity TC5514;

architecture rtl of TC5514 is

    -------------------------------------------------------------------------
    -- Memory definition
    -------------------------------------------------------------------------
    type ram_t is array (natural range <>) of std_logic_vector(3 downto 0);
    signal ram : ram_t(0 to 1023) := (others => (others => '0'));

    -------------------------------------------------------------------------
    -- Internal signals
    -------------------------------------------------------------------------
    signal addr     : natural range 0 to 1023;
    signal data_in  : std_logic_vector(3 downto 0);
    signal data_out : std_logic_vector(3 downto 0);

begin

    -------------------------------------------------------------------------
    -- Address conversion
    -------------------------------------------------------------------------
    addr <= to_integer(unsigned(A));

    -------------------------------------------------------------------------
    -- Split bidirectional bus
    -------------------------------------------------------------------------
    data_in <= IO;

    -------------------------------------------------------------------------
    -- Write logic (asynchronous)
    -------------------------------------------------------------------------
    process(all)
    begin
        if CSn = '0' and RW = '0' then
            ram(addr) <= data_in;
        end if;
    end process;

    -------------------------------------------------------------------------
    -- Read path (combinational)
    -------------------------------------------------------------------------
    data_out <= ram(addr);

    -------------------------------------------------------------------------
    -- Tri-state output control
    -------------------------------------------------------------------------
    IO <= data_out when (CSn = '0' and RW = '1' and OEn = '0')
          else (others => 'Z');

end architecture rtl;
