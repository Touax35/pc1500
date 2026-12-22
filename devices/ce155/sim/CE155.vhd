-- SPDX-License-Identifier: GPL-3.0-or-later
-- =============================================================================
-- Entity Name:  CE155
-- Description:  Memory decoder and interface controller for HM6116 SRAM banks.
--               Uses a 3-to-8 decoder (TC40H138) to map memory addresses.
--               SIMULATION MODEL. The synthesisable version is in ../rtl/.
-- =============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity CE155 is
    port (
        -- Control and Decoding Inputs
        Y0    : in  std_logic;
        DME0  : in  std_logic;
        S     : in  std_logic_vector(3 downto 0);
        ODn   : in  std_logic;
        RWn   : in  std_logic;

        -- Address and Data Buses
        AD    : in  std_logic_vector(15 downto 0);
        D     : inout std_logic_vector(7 downto 0)
    );
end CE155;

architecture behavioral of CE155 is

    -------------------------------------------------------------------------
    -- Internal Signals
    -------------------------------------------------------------------------
    signal Y_dec : std_logic_vector(7 downto 0);

begin

    -------------------------------------------------------------------------
    -- Address Decoder (Direct Entity Instantiation)
    -------------------------------------------------------------------------
    DECODER_INST : entity work.TC40H138
        port map (
            A    => AD(11) & AD(13) & AD(12),
            G1   => DME0,
            nG2A => Y0,
            nG2B => '0',   -- active low: enabled (see ../doc/CE155_connections.md)
            Y    => Y_dec
        );

    -------------------------------------------------------------------------
    -- Primary Memory Bank (Bank 7)
    -------------------------------------------------------------------------
    SRAM_BANK7 : entity work.HM6116
        port map (
            A   => AD(10 downto 0),
            IO  => D,
            CSn => Y_dec(7),
            OEn => ODn,
            WEn => RWn
        );

    -------------------------------------------------------------------------
    -- Secondary Memory Banks (Banks 0 to 2)
    -------------------------------------------------------------------------
    GEN_SRAM : for i in 0 to 2 generate
        SRAM_INST : entity work.HM6116
            port map (
                A   => AD(10 downto 0),
                IO  => D,
                CSn => S(i),
                OEn => ODn,
                WEn => RWn
            );
    end generate GEN_SRAM;

end architecture behavioral;
