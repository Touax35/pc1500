-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Entity: SC613128F
-- Description: 16KB Read-Only Memory (ROM) simulation model for the SC-618128F.
--              Features asynchronous read access and active-low dual output 
--              enable controls.
--------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Custom package containing 'rom_array_t' type and 'rom_data' constant
use work.SC613128F_pkg.ALL;

entity SC613128F is
    port (
        -- Input Control Signals
        nOE0 : in std_logic;                     -- Output Enable 0 (Active Low)
        nOE1 : in std_logic;                     -- Output Enable 1 (Active Low)
        A    : in std_logic_vector(13 downto 0); -- 14-bit Address bus (16KB range)
        
        -- Output Data Bus
        D    : out std_logic_vector(7 downto 0)  -- 8-bit Data output
    );
end entity SC613128F;

architecture SC613128F_arch of SC613128F is

    subtype constrained_rom_t is rom_array_t(0 to rom_data'length-1);
    signal ROM : constrained_rom_t := rom_data;
    
begin

    D <= ROM(to_integer(unsigned(A))) when (nOE0 = '0' and nOE1 = '0') 
         else (others => 'Z');

end architecture SC613128F_arch;
