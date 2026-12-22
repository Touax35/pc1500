-- SPDX-License-Identifier: GPL-3.0-or-later
-- CE155_core: SRAM module (memory decoder plus four HM6116), without
-- tri-state. Synthesisable version of devices/ce155/sim/CE155.vhd, built from the
-- entities TC40H138 and HM6116 in ../../rtl (they are not copied here).
--
-- Differences from the simulation model:
--   * clk is a new port (the RAM write clock, see HM6116.vhd).
--   * The bidirectional bus D is split: DI is the write data, DO the read
--     data, DOE = '1' when any selected bank drives the bus. If two banks
--     are selected at the same time the model gives 'X'; here DO is the OR
--     of their data.
--
-- REG_READ is for an FPGA only: the four RAMs then map to block RAM.
--
-- CE155.vhd puts the real bidirectional pin D around this entity. Inside an
-- FPGA use CE155_core.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity CE155_core is
    generic (
        REG_READ : boolean := false   -- true: registered RAM read, one clk after AD (block RAM, see HM6116.vhd)
    );
    port (
        clk   : in  std_logic;
        Y0    : in  std_logic;
        DME0  : in  std_logic;
        S     : in  std_logic_vector(3 downto 0);
        ODn   : in  std_logic;
        RWn   : in  std_logic;
        AD    : in  std_logic_vector(15 downto 0);
        DI    : in  std_logic_vector(7 downto 0);
        DO    : out std_logic_vector(7 downto 0);
        DOE   : out std_logic
    );
end CE155_core;

architecture rtl of CE155_core is
    signal Y_dec : std_logic_vector(7 downto 0);
    type bank_do_t is array (0 to 3) of std_logic_vector(7 downto 0);
    signal bank_do  : bank_do_t;
    signal bank_oe  : std_logic_vector(3 downto 0);
    signal bank_csn : std_logic_vector(3 downto 0);
begin
    DECODER_INST : entity work.TC40H138
        port map (
            A    => AD(11) & AD(13) & AD(12),
            G1   => DME0,
            nG2A => Y0,
            nG2B => '0',                       -- active low: enabled (see ../doc/CE155_connections.md)
            Y    => Y_dec
        );

    -- Bank 3 is selected by the decoder (Y7), banks 0 to 2 by S(0) to S(2).
    bank_csn <= Y_dec(7) & S(2 downto 0);

    GEN_SRAM : for i in 0 to 3 generate
        SRAM_INST : entity work.HM6116
            generic map (REG_READ => REG_READ)
            port map (
                clk => clk,
                A   => AD(10 downto 0),
                DI  => DI,
                DO  => bank_do(i),
                DOE => bank_oe(i),
                CSn => bank_csn(i),
                OEn => ODn,
                WEn => RWn
            );
    end generate GEN_SRAM;

    DO  <= (bank_do(0) and (7 downto 0 => bank_oe(0)))
        or (bank_do(1) and (7 downto 0 => bank_oe(1)))
        or (bank_do(2) and (7 downto 0 => bank_oe(2)))
        or (bank_do(3) and (7 downto 0 => bank_oe(3)));
    DOE <= bank_oe(0) or bank_oe(1) or bank_oe(2) or bank_oe(3);
end architecture rtl;
