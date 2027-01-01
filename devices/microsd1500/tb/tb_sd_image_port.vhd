-- SPDX-License-Identifier: GPL-3.0-or-later
-- sd_image_port against the SD card model. tb/test_image.py makes the card and the list of
-- operations, and checks the result. The bytes are those of cpm5801/os/sdport.inc.
--
-- OPS, one operation a line:
--   R block        read (CMD17)
--   W block seed   write (CMD24) sector_byte(seed, i)
--   X cmd block    send another command, take its R1
--   I 0            start the card (CMD0, CMD8, ACMD41, CMD58)
-- RESULT, one line for each: operation, block, R1 or FF, 0 = done, time in us, and the data of R.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sd_model_pkg.all;
use std.textio.all;
use std.env.all;

entity tb_sd_image_port is
    generic (
        IMAGE   : string := "card.hex";
        DUMP    : string := "dump.hex";
        OPS     : string := "ops.txt";
        RESULT  : string := "result.txt";
        SECTORS : positive := 4096;
        FAULT   : natural := 0;
        SKIP    : natural := 0
    );
end entity;

architecture sim of tb_sd_image_port is
    subtype byte_t is std_logic_vector(7 downto 0);
    signal clk : std_logic := '0';
    signal pb, pa : byte_t := x"FF";
    signal pc : std_logic_vector(3 downto 0) := "0000";
    signal ready, crc_ok, cs_n, sclk, mosi, miso, dump_req : std_logic := '0';
    signal status : std_logic_vector(5 downto 0);
begin
    clk <= not clk after 18.5 ns;                      -- 27 MHz

    dut : entity work.sd_image_port
        port map (clk => clk, pb => pb, pa => pa, pc => pc, ready => ready, crc_ok => crc_ok,
                  sd_cs_n => cs_n, sd_sclk => sclk, sd_mosi => mosi, sd_miso => miso, status => status);
    miso <= 'H';
    card : entity work.sd_card_model
        generic map (SECTORS => SECTORS, IMAGE => IMAGE, DUMP => DUMP, FAULT => FAULT, SKIP => SKIP)
        port map (cs_n => cs_n, sclk => sclk, mosi => mosi, miso => miso, dump_req => dump_req);

    process
        file     fo, fr : text;
        variable lo, lr : line;
        variable op : character;
        variable n, k : natural;
        variable r, r1 : byte_t;
        variable t0 : time;
        variable ok : boolean;
        type data_t is array (0 to 511) of byte_t;
        variable buf : data_t;

        procedure pc_set(b : natural; v : std_logic) is
        begin
            wait until rising_edge(clk);
            pc(b) <= v;
            wait for 1 us;
        end procedure;
        procedure xchg(d : byte_t) is
        begin
            pb <= d;
            wait for 1 us;
            wait until rising_edge(clk);
            pc(2) <= not pc(2);
            wait until rising_edge(clk);
            wait for 1 ns;
            if ready = '0' then wait until ready = '1' for 1 sec; end if;
            assert ready = '1' report "FAILED: never ready" severity failure;
            r := pa;
        end procedure;
        procedure command(c : natural; a : std_logic_vector(31 downto 0)) is
        begin
            pc_set(0, '0'); xchg(x"FF");
            pc_set(0, '1'); xchg(x"FF");
            xchg("01" & std_logic_vector(to_unsigned(c, 6)));
            for i in 3 downto 0 loop xchg(a(i * 8 + 7 downto i * 8)); end loop;
            if c = 0 then xchg(x"95"); elsif c = 8 then xchg(x"87"); else xchg(x"01"); end if;
            for i in 1 to 10 loop
                xchg(x"FF");
                exit when r(7) = '0';
            end loop;
            r1 := r;
        end procedure;
        procedure start is
        begin
            pc <= "0" & pc(2) & "00";
            wait for 1 us;
            for i in 1 to 12 loop xchg(x"FF"); end loop;
            command(0, x"00000000");
            assert r1 = x"01" report "FAILED: CMD0" severity error;
            command(8, x"000001AA");
            for i in 1 to 4 loop xchg(x"FF"); end loop;
            assert r = x"AA" report "FAILED: CMD8" severity error;
            loop
                command(55, x"00000000");
                command(41, x"40000000");
                exit when r1 = x"00";
            end loop;
            command(58, x"00000000");
            xchg(x"FF");
            assert r(6) = '1' report "FAILED: not SDHC" severity error;
            for i in 1 to 3 loop xchg(x"FF"); end loop;
            pc_set(1, '1');
            pc_set(0, '0'); xchg(x"FF");
        end procedure;
    begin
        wait for 10 us;
        file_open(fo, OPS, read_mode);
        file_open(fr, RESULT, write_mode);
        while not endfile(fo) loop
            readline(fo, lo);
            read(lo, op); read(lo, n);
            t0 := now;
            ok := false;
            case op is
                when 'I' => start; ok := true; r1 := x"00";
                when 'X' =>
                    read(lo, k);
                    command(n, std_logic_vector(to_unsigned(k, 32)));
                    ok := r1 = x"00";
                when 'R' =>
                    command(17, std_logic_vector(to_unsigned(n, 32)));
                    if r1 = x"00" then
                        pc_set(3, '1');
                        for i in 1 to 100000 loop xchg(x"FF"); exit when r /= x"FF"; end loop;
                        if r = x"FE" then
                            pc_set(3, '0');
                            for i in 0 to 511 loop xchg(x"FF"); buf(i) := r; end loop;
                            xchg(x"FF"); xchg(x"FF");
                            ok := crc_ok = '1';
                        end if;
                        pc_set(3, '0');
                    end if;
                when 'W' =>
                    read(lo, k);
                    command(24, std_logic_vector(to_unsigned(n, 32)));
                    if r1 = x"00" then
                        xchg(x"FF"); xchg(x"FE");
                        for i in 0 to 511 loop xchg(sector_byte(k, i)); end loop;
                        xchg(x"FF"); xchg(x"FF"); xchg(x"FF");
                        if (r and x"1F") = x"05" then
                            for i in 1 to 100000 loop xchg(x"FF"); exit when r = x"FF"; end loop;
                            command(13, x"00000000");
                            if r1 = x"00" then xchg(x"FF"); ok := r = x"00"; end if;
                        end if;
                    end if;
                when others => report "FAILED: bad operation" severity failure;
            end case;
            write(lr, op & " "); write(lr, n); write(lr, ' '); hwrite(lr, r1);
            if ok then write(lr, string'(" 0 ")); else write(lr, string'(" 1 ")); end if;
            write(lr, (now - t0) / 1 us);
            if op = 'R' and ok then
                write(lr, ' ');
                for i in 0 to 511 loop hwrite(lr, buf(i)); end loop;
            end if;
            writeline(fr, lr);
            pc_set(0, '0'); xchg(x"FF");
        end loop;
        file_close(fr);
        dump_req <= '1';
        wait for 1 us;
        report "END status " & to_string(status);
        finish;
    end process;
end architecture;
