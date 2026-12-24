-- SPDX-License-Identifier: GPL-3.0-or-later
-- The address decode of microsd1500: ROM banks, PV, RAM and LH5810 in ME1.
-- The card and the ROM routines are tested by tb_rom.vhd.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.microsd1500_rom_pkg.all;

entity tb_microsd1500 is end entity;

architecture sim of tb_microsd1500 is
    signal clk, phi, reset : std_logic := '0';
    signal ad : std_logic_vector(15 downto 0) := x"0000";
    signal di, do : std_logic_vector(7 downto 0) := x"00";
    signal me1, pv, pu : std_logic := '0';
    signal rw : std_logic := '1';
    signal dme0 : std_logic := '0';
    signal doe, sclk, cs_n, mosi : std_logic;
begin
    clk <= not clk after 10 ns;
    phi <= not phi after 200 ns;

    dut : entity work.microsd1500
        port map (clk => clk, RESET => reset, PHI_OS => phi, AD => ad, DI => di, DO => do, DOE => doe,
                  ME1 => me1, RW => rw, DME0 => dme0, PV => pv, PU => pu, INT_O => open,
                  sd_clk => sclk, sd_cs_n => cs_n, sd_mosi => mosi, sd_miso => '1');

    process
        variable fails : natural := 0;
        procedure check(ok : boolean; msg : string) is
        begin
            if ok then report "PASS: " & msg; else fails := fails + 1; report "FAIL: " & msg; end if;
        end procedure;
        -- A bus cycle: the address is stable over a rising edge of PHI_OS
        procedure cycle(a : std_logic_vector(15 downto 0); m1, r : std_logic; d : std_logic_vector(7 downto 0) := x"00") is
        begin
            wait until falling_edge(phi);
            ad <= a; me1 <= m1; rw <= r; di <= d; dme0 <= not m1;
            wait until rising_edge(phi);
            wait until falling_edge(phi);
        end procedure;
        procedure finish_cycle is
        begin
            me1 <= '0'; dme0 <= '0'; rw <= '1'; ad <= x"0000"; wait for 40 ns;
        end procedure;
        procedure read(a : std_logic_vector(15 downto 0); m1 : std_logic; want : std_logic_vector(7 downto 0); msg : string) is
        begin
            cycle(a, m1, '1');
            check(doe = '1' and do = want, msg & " (got " & to_hstring(do) & ")");
            finish_cycle;
        end procedure;
        procedure silent(a : std_logic_vector(15 downto 0); m1, r : std_logic; msg : string) is
        begin
            cycle(a, m1, r);
            check(doe = '0', msg);
            finish_cycle;
        end procedure;
        procedure write(a : std_logic_vector(15 downto 0); d : std_logic_vector(7 downto 0)) is
        begin
            cycle(a, '1', '0', d);
            finish_cycle;
        end procedure;
    begin
        reset <= '1'; wait for 2 us; reset <= '0'; wait for 1 us;
        check(cs_n = '1', "the card is not selected after reset");
        read(x"8000", '0', MICROSD_ROM(0), "ROM, bank 0, first byte");
        read(x"9000", '0', MICROSD_ROM(16#1000#), "ROM, bank 0, keyword table");
        read(x"9FFF", '0', MICROSD_ROM(16#1FFF#), "ROM, bank 0, last byte");
        pu <= '1';
        read(x"8000", '0', MICROSD_ROM(16#2000#), "ROM, bank 1, first byte");
        read(x"9FFF", '0', MICROSD_ROM(16#3FFF#), "ROM, bank 1, last byte");
        pu <= '0';
        pv <= '1';
        silent(x"8000", '0', '1', "ROM hidden while PV = 1");
        pv <= '0';
        silent(x"A000", '0', '1', "nothing at A000 in ME0");
        silent(x"7FFF", '0', '1', "nothing at 7FFF in ME0");
        silent(x"8000", '0', '0', "a write to the ROM is not answered");
        write(x"9800", x"12"); write(x"9FFF", x"34"); write(x"9801", x"56");
        read(x"9800", '1', x"12", "RAM, first byte");
        read(x"9FFF", '1', x"34", "RAM, last byte");
        read(x"9801", '1', x"56", "RAM, second byte");
        pv <= '1';
        read(x"9800", '1', x"12", "the RAM does not depend on PV");
        pv <= '0';
        silent(x"8800", '1', '1', "nothing at 8800 in ME1");
        silent(x"A000", '1', '1', "nothing at A000 in ME1");
        silent(x"B008", '1', '1', "nothing at B008 in ME1 (the CE-150 is there)");
        silent(x"F00A", '1', '1', "nothing at F00A in ME1 (the PC-1500 ports are there)");
        write(x"900C", x"A5");                              -- DDA of the LH5810
        read(x"900C", '1', x"A5", "LH5810 register");
        read(x"97FC", '1', x"A5", "the LH5810 repeats up to 97FF");
        write(x"900C", x"00");
        write(x"900D", x"FF"); write(x"9008", x"01");       -- DDB, then PC0: select the card
        wait for 1 us;
        check(cs_n = '0', "PC0 selects the card");
        if fails = 0 then report "ALL CHECKS PASSED"; else report "CHECKS FAILED"; end if;
        finish;
    end process;
end architecture;
