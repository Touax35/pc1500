-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC5514 / rtl
-- File                : components/rtl/TC5514.vhd
-- Purpose             : Synthesisable model of the Toshiba TC5514 static RAM,
--                       1K x 4 bits.
-- Reference model     : components/sim/TC5514.vhd
-- Documentation       : components/doc/TC5514.md
--
-- Truth table:
--   CSn RW | write to RAM | DOE | DO
--    1   x |     no       |  0  | word at A (ignored by the user, DOE = 0)
--    0   1 |     no       |  1  | word at A
--    0   0 |     yes      |  0  | word at A (not driven out)
--
-- Differences from the simulation model (same as components/rtl/HM6116.vhd):
--   * clk is a new port: the write is synchronous. It happens on every rising
--     clk while CSn = '0' and RW = '0', so the word holds the last bus value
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

entity TC5514 is
    generic (
        REG_READ : boolean := false   -- true: DO is registered, one clk after A (maps to block RAM)
    );
    port (
        clk : in  std_logic;                      -- write clock, faster than the bus cycle
        A   : in  std_logic_vector(9 downto 0);   -- address, A(9) is the MSB
        DI  : in  std_logic_vector(3 downto 0);   -- write data
        DO  : out std_logic_vector(3 downto 0);   -- read data (valid when DOE = '1')
        DOE : out std_logic;                      -- '1' = the chip drives the bus
        CSn : in  std_logic;                      -- chip enable, active low
        RW  : in  std_logic                       -- '1' = read, '0' = write
    );
end entity TC5514;

architecture rtl of TC5514 is
    type ram_t is array (0 to 1023) of std_logic_vector(3 downto 0);
    -- Power-up contents are zero: a simulation and FPGA convention, the real
    -- SRAM is undefined at power-up.
    signal ram : ram_t := (others => (others => '0'));
begin
    -- Synchronous write: one word per clk while the write is active.
    wr : if not REG_READ generate
        process (clk)
        begin
            if rising_edge(clk) then
                if CSn = '0' and RW = '0' then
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
                if CSn = '0' and RW = '0' then
                    ram(to_integer(unsigned(A))) <= DI;
                end if;
                DO <= ram(to_integer(unsigned(A)));
            end if;
        end process;
    end generate rd;

    DOE <= '1' when (CSn = '0' and RW = '1') else '0';
end architecture rtl;
