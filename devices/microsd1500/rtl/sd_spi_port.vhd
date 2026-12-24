-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================
-- SPI byte port between an LH5810 and a microSD card. The LH5801 program does
-- everything else: commands, start-up and FAT32.
--
-- LH5810 side:
--   PB  byte to send            (the program sets DDB = FF)
--   PA  byte received           (DDA = 00)
--   PC0 card select, 1 = selected
--   PC1 speed, 0 = CLK/128 for card start-up, 1 = CLK/2
--   PC2 every change starts the transfer of one byte
--   PC3 1 = clear the CRC of the received bits
--   CL1 CRC good, 1 = the CRC16 of all bits received since then is 0, as it is
--       after a data block and its two CRC bytes (read it in bit 7 of MSK)
--   IRQ ready, 1 = no transfer running (read it in bit 4 of MSK)
-- The LH5810 clears PC on reset: card not selected, low speed.
--
-- CLK may be 12.8 to 50 MHz: the card needs 100 to 400 kHz in start-up and at
-- most 25 MHz afterwards. PC and PB must come from registers clocked by CLK.
-- One shift register serves both directions. MISO is sampled on the CLK edge
-- that raises SCLK.
-- ============================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sd_spi_port is
    port (
        clk     : in  std_logic;
        pb      : in  std_logic_vector(7 downto 0);
        pa      : out std_logic_vector(7 downto 0);
        pc      : in  std_logic_vector(3 downto 0);
        ready   : out std_logic;
        crc_ok  : out std_logic;
        sd_cs_n : out std_logic;
        sd_sclk : out std_logic;
        sd_mosi : out std_logic;
        sd_miso : in  std_logic                       -- needs a pull-up
    );
end entity sd_spi_port;

architecture rtl of sd_spi_port is
    signal div    : unsigned(5 downto 0) := (others => '0');
    signal shift  : std_logic_vector(7 downto 0) := (others => '1');
    signal sample : std_logic := '1';
    signal phase  : unsigned(3 downto 0) := (others => '0');  -- bit number, SCLK
    signal active : std_logic := '0';
    signal crc    : std_logic_vector(15 downto 0) := (others => '0');
    signal seen   : std_logic := '0';                 -- PC2 of the last transfer
begin
    pa      <= shift;
    ready   <= not active and (pc(2) xnor seen);
    crc_ok  <= '1' when crc = x"0000" else '0';
    sd_cs_n <= not pc(0);
    sd_sclk <= phase(0);
    sd_mosi <= shift(7);

    process (clk)
        variable fb : std_logic;
    begin
        if rising_edge(clk) then
            div <= div + 1;
            if active = '0' then
                if pc(2) /= seen then
                    seen   <= pc(2);
                    active <= '1';
                    shift  <= pb;
                    div    <= (others => '0');
                end if;
            elsif pc(1) = '1' or div = 63 then
                phase <= phase + 1;
                if phase(0) = '0' then
                    sample <= sd_miso;
                else
                    shift <= shift(6 downto 0) & sample;
                    -- x^16 + x^12 + x^5 + 1
                    fb      := crc(15) xor sample;
                    crc     <= crc(14 downto 0) & fb;
                    crc(5)  <= crc(4) xor fb;
                    crc(12) <= crc(11) xor fb;
                    if phase = 15 then
                        active <= '0';
                    end if;
                end if;
            end if;
            if pc(3) = '1' then
                crc <= (others => '0');
            end if;
        end if;
    end process;
end architecture rtl;
