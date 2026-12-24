-- SPDX-License-Identifier: GPL-3.0-or-later
-- Bus tests of TRAM (P2.3): ROM and PV, the address windows in ME0 and ME1, then a replay of
-- the accesses that the emulator recorded (tb/bus_trace.txt, made by tram5801/tests/record_bus.sh).
-- Every read of the replay must give the value that the C model gave.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.TRAM_rom_pkg.all;

entity tb_tram_bus is
    generic (TRACE : string := "devices/tram/tb/bus_trace.txt");
end entity;

architecture sim of tb_tram_bus is
    constant T : time := 770 ns;
    signal clk, pos, reset : std_logic := '0';
    signal ad : std_logic_vector(15 downto 0) := (others => '0');
    signal di, dout : std_logic_vector(7 downto 0) := (others => '0');
    signal doe, me1, rw, dme0, pv : std_logic := '0';
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 5 ns;
    pos <= not pos after T / 2;
    dut : entity work.TRAM
        generic map (RESET_CYCLES => 20, RS0_CYCLES => 10)
        port map (clk => clk, RESET => reset, PHI_OS => pos, AD => ad, DI => di, DO => dout, DOE => doe,
                  ME1 => me1, RW => rw, DME0 => dme0, PV => pv);

    process
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
        procedure idle is
        begin
            me1 <= '0'; rw <= '1'; ad <= x"0000"; wait for 3 * T;
        end procedure;
        -- one bus cycle, then an idle cycle. Reads are sampled late in the cycle.
        procedure cyc(a : std_logic_vector(15 downto 0); m1, w, v : std_logic; d : std_logic_vector(7 downto 0)) is
        begin
            ad <= a; me1 <= m1; rw <= not w; pv <= v; di <= d; dme0 <= '1';
            wait for 2 * T + T / 2;
        end procedure;
        file f : text;
        variable l : line;
        variable kind : character;
        variable addr, val : std_logic_vector(15 downto 0);
        variable hx : string(1 to 4);
        variable h2 : string(1 to 2);
        variable sp : character;
        variable n, nbad : natural := 0;
        variable st : file_open_status;
        function hex(s : string) return std_logic_vector is
            variable r : unsigned(15 downto 0) := (others => '0');
            variable c : integer;
        begin
            for i in s'range loop
                c := character'pos(s(i));
                if c >= 48 and c <= 57 then c := c - 48;
                elsif c >= 65 and c <= 70 then c := c - 55;
                else c := c - 87; end if;
                r := r(11 downto 0) & to_unsigned(c, 4);
            end loop;
            return std_logic_vector(r);
        end function;
    begin
        reset <= '1'; me1 <= '0'; rw <= '1'; pv <= '0'; dme0 <= '1';
        wait for 3 * T; reset <= '0'; wait for 3 * T;

        -- ROM: code at 8000H, table PAR at 8800H, table DISK at 9000H
        cyc(x"8000", '0', '0', '0', x"00"); wait for 20 ns;
        chk("8000 reads the first code byte, DOE", doe = '1' and dout = TRAM_DATA(0));
        idle;
        cyc(x"8800", '0', '0', '0', x"00"); wait for 20 ns;
        chk("8800 reads 55 (table PAR)", doe = '1' and dout = x"55");
        idle;
        cyc(x"9000", '0', '0', '0', x"00"); wait for 20 ns;
        chk("9000 reads 55 (table DISK)", doe = '1' and dout = x"55");
        idle;
        cyc(x"9FFF", '0', '0', '0', x"00"); wait for 20 ns;
        chk("9FFF is the last ROM byte", doe = '1' and dout = TRAM_DATA(8191));
        idle;
        cyc(x"8000", '0', '0', '1', x"00"); wait for 20 ns;
        chk("PV high hides the ROM", doe = '0');
        idle;
        cyc(x"7FFF", '0', '0', '0', x"00"); wait for 20 ns;
        chk("7FFF is not the module", doe = '0');
        idle;
        cyc(x"A000", '0', '0', '0', x"00"); wait for 20 ns;
        chk("A000 is not the module (CE-150 ROM)", doe = '0');
        idle;
        cyc(x"9000", '0', '0', '0', x"00"); wait for 20 ns;
        chk("9000 in ME0 gives ROM, not the LH5811", doe = '1' and dout = TRAM_DATA(16#1000#));
        idle;
        cyc(x"8000", '1', '0', '0', x"00"); wait for 20 ns;
        chk("8000 in ME1 is not the module", doe = '0');
        idle;
        cyc(x"B00C", '1', '0', '0', x"00"); wait for 20 ns;
        chk("B00C in ME1 is not the module", doe = '0');
        idle;
        -- the ROM image must be the one of the build (the bytes that matter for the tables)
        for i in 0 to 15 loop
            cyc(std_logic_vector(to_unsigned(16#8000# + i, 16)), '0', '0', '0', x"00"); wait for 20 ns;
            chk("ROM byte " & integer'image(i), dout = TRAM_DATA(i));
            idle;
        end loop;

        -- wait for the reset delay (20 cycles) to end
        wait for 30 * T;

        file_open(st, f, TRACE, read_mode);
        chk("trace file opens", st = open_ok);
        while not endfile(f) loop
            readline(f, l);
            read(l, kind); read(l, sp);
            read(l, hx); addr := hex(hx);
            read(l, sp); read(l, sp); read(l, sp);        -- " = "
            read(l, h2); val := hex(h2);
            n := n + 1;
            if kind = 'W' then
                cyc(addr, '1', '1', '0', val(7 downto 0));
            else
                cyc(addr, '1', '0', '0', x"00");
                if not (doe = '1' and dout = val(7 downto 0)) then
                    nbad := nbad + 1;
                    report "replay " & integer'image(n) & ": read " & to_hstring(addr) & " got " & to_hstring(dout)
                           & " want " & to_hstring(val(7 downto 0)) & " DOE=" & std_logic'image(doe) severity warning;
                end if;
            end if;
            idle;
        end loop;
        file_close(f);
        chk("replay of " & integer'image(n) & " recorded accesses, " & integer'image(nbad) & " differ", n >= 200 and nbad = 0);

        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
