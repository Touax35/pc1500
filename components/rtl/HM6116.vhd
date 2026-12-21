-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : HM6116 / rtl
-- File                : components/rtl/HM6116.vhd
-- Purpose             : Synthesisable model of the Hitachi HM6116 static RAM,
--                       2K x 8 bits.
-- Reference model     : components/sim/HM6116.vhd
-- Documentation       : components/doc/HM6116.md
--
-- Truth table:
--   CSn WEn OEn | write to RAM | DOE
--    1   x   x  |     no       |  0
--    0   0   x  |     yes      |  0
--    0   1   0  |     no       |  1   (read: DO is valid)
--    0   1   1  |     no       |  0   (outputs disabled)
--
-- Differences from the simulation model:
--   * clk is a new port: the write is synchronous. It happens on every rising
--     clk while CSn = '0' and WEn = '0', so the word holds the last bus value
--     (as the level-sensitive model does). clk must be much faster than the
--     bus cycle.
--   * The bidirectional IO bus is split: DI is the write data, DO the read data,
--     and DOE = '1' when the chip drives the bus. Outside the chip, drive the
--     bus with DO when DOE = '1'.
--   * No undefined-address or tAW checks, no 'X' read data.
-- The read is asynchronous, so the array maps to distributed RAM. With REG_READ it is registered
-- (one clk after A) and the array can map to block RAM. REG_READ is not a chip feature.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity HM6116 is
    generic (
        REG_READ : boolean := false   -- true: DO is registered, one clk after A (maps to block RAM)
    );
    port (
        clk : in  std_logic;                       -- write clock, faster than the bus cycle
        A   : in  std_logic_vector(10 downto 0);   -- address, A(10) is the MSB
        DI  : in  std_logic_vector(7 downto 0);    -- write data
        DO  : out std_logic_vector(7 downto 0);    -- read data (valid when DOE = '1')
        DOE : out std_logic;                       -- '1' = the chip drives the bus
        CSn : in  std_logic;                       -- chip select, active low
        OEn : in  std_logic;                       -- output enable, active low
        WEn : in  std_logic                        -- write enable, active low
    );
end entity HM6116;

architecture rtl of HM6116 is
    type ram_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    -- Power-up contents are zero: a simulation and FPGA convention, the real
    -- SRAM is undefined at power-up.
    signal ram : ram_t := (others => (others => '0'));
begin
    -- Synchronous write: one word per clk while the write is active.
    wr : if not REG_READ generate
        process (clk)
        begin
            if rising_edge(clk) then
                if CSn = '0' and WEn = '0' then
                    ram(to_integer(unsigned(A))) <= DI;
                end if;
            end if;
        end process;

        -- Asynchronous read.
        DO <= ram(to_integer(unsigned(A)));
    end generate wr;

    -- Registered read: the write and the read are in one process, so the tool can use block RAM.
    rd : if REG_READ generate
        process (clk)
        begin
            if rising_edge(clk) then
                if CSn = '0' and WEn = '0' then
                    ram(to_integer(unsigned(A))) <= DI;
                end if;
                DO <= ram(to_integer(unsigned(A)));
            end if;
        end process;
    end generate rd;

    DOE <= '1' when (CSn = '0' and WEn = '1' and OEn = '0') else '0';
end architecture rtl;
