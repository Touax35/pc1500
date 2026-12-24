-- SPDX-License-Identifier: GPL-3.0-or-later
-- CRC functions and error codes shared by the microSD blocks
library ieee;
use ieee.std_logic_1164.all;

package sd_pkg is
    subtype sd_err_t is std_logic_vector(3 downto 0);
    constant SD_OK           : sd_err_t := x"0";
    constant SD_NO_CARD      : sd_err_t := x"1";  -- no answer to CMD0
    constant SD_BAD_CARD     : sd_err_t := x"2";  -- unusable voltage or answer
    constant SD_INIT_TIMEOUT : sd_err_t := x"3";  -- card never left the idle state
    constant SD_CMD_ERROR    : sd_err_t := x"4";  -- read or write command refused
    constant SD_READ_TIMEOUT : sd_err_t := x"5";  -- no data from the card
    constant SD_READ_ERROR   : sd_err_t := x"6";  -- card sent an error token
    constant SD_READ_CRC     : sd_err_t := x"7";  -- data CRC mismatch
    constant SD_WRITE_REJECT : sd_err_t := x"8";  -- card refused the data block
    constant SD_WRITE_BUSY   : sd_err_t := x"9";  -- card stayed busy
    constant SD_WRITE_STATUS : sd_err_t := x"A";  -- CMD13 reported an error

    -- CRC7, x^7 + x^3 + 1
    function crc7_byte(crc : std_logic_vector(6 downto 0); d : std_logic_vector(7 downto 0))
        return std_logic_vector;
    -- CRC16-CCITT, x^16 + x^12 + x^5 + 1, start value 0
    function crc16_byte(crc : std_logic_vector(15 downto 0); d : std_logic_vector(7 downto 0))
        return std_logic_vector;
end package sd_pkg;

package body sd_pkg is
    function crc7_byte(crc : std_logic_vector(6 downto 0); d : std_logic_vector(7 downto 0))
        return std_logic_vector is
        variable c  : std_logic_vector(6 downto 0) := crc;
        variable fb : std_logic;
    begin
        for i in 7 downto 0 loop
            fb := c(6) xor d(i);
            c  := c(5 downto 0) & fb;
            c(3) := c(3) xor fb;
        end loop;
        return c;
    end function;

    function crc16_byte(crc : std_logic_vector(15 downto 0); d : std_logic_vector(7 downto 0))
        return std_logic_vector is
        variable c  : std_logic_vector(15 downto 0) := crc;
        variable fb : std_logic;
    begin
        for i in 7 downto 0 loop
            fb := c(15) xor d(i);
            c  := c(14 downto 0) & fb;
            c(5)  := c(5) xor fb;
            c(12) := c(12) xor fb;
        end loop;
        return c;
    end function;
end package body sd_pkg;
