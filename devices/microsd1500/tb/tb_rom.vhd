-- SPDX-License-Identifier: GPL-3.0-or-later
-- The ROM routines on the real parts: LH5801_core (the cpu5801 CPU), microsd1500
-- (ROM, RAM, LH5810 and SPI port) and sd_card_model. The CPU runs
-- microsd1500/rom/test_main.asm from C000, which calls the entry points of the
-- ROM. The testbench gives it commands through RAM and follows a script
-- (microsd1500/tools/test_fat32.py writes it and checks the output).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use std.textio.all;
use work.sd_model_pkg.all;

entity tb_rom is
    generic (
        KIND    : natural := 0;
        FAULT   : natural := 0;
        SKIP    : natural := 0;
        SECTORS : positive := 2048;
        IMAGES  : boolean := false;                  -- the board with sd_image_port
        CPP     : positive := 4;                     -- clk cycles per pOS period
        ROM     : string := "rom.txt";
        IMAGE   : string := "image.txt";
        SCRIPT  : string := "script.txt";
        OUTPUT  : string := "output.txt";
        DUMP    : string := ""
    );
end entity;

architecture sim of tb_rom is
    constant PERIOD : time := 37.037 ns;             -- 27 MHz
    type mem_t is array (natural range <>) of std_logic_vector(7 downto 0);
    subtype rom_t is mem_t(16#C000# to 16#FFFF#);

    impure function load_rom return rom_t is
        file f : text open read_mode is ROM;
        variable l : line;
        variable a : std_logic_vector(15 downto 0);
        variable b : std_logic_vector(7 downto 0);
        variable m : rom_t := (others => x"FF");
    begin
        while not endfile(f) loop
            readline(f, l); hread(l, a); hread(l, b);
            m(to_integer(unsigned(a))) := b;
        end loop;
        return m;
    end function;
    constant ROM_MEM : rom_t := load_rom;

    signal clk    : std_logic := '0';
    signal resetn : std_logic := '0';
    signal reset  : std_logic;
    signal pos, me0, me1, rwn, d_oe, pu, pv, mod_oe : std_logic;
    signal ad     : std_logic_vector(15 downto 0);
    signal d_in, d_out, mod_do : std_logic_vector(7 downto 0);
    -- RAM 7000-77FF starts with junk, as after power-on
    signal ram    : mem_t(16#7000# to 16#77FF#) := (others => x"A5");
    signal poke   : std_logic := '0';
    signal poke_a : natural := 16#7000#;
    signal poke_d : std_logic_vector(7 downto 0) := x"00";
    signal out_strobe : std_logic := '0';
    signal out_byte   : std_logic_vector(7 downto 0);
    signal wr_q   : std_logic := '0';
    signal dump_req : std_logic := '0';
    signal cs_n, sclk, mosi, miso, miso_01 : std_logic;
begin
    clk <= not clk after PERIOD / 2;
    miso <= 'H';
    miso_01 <= to_x01(miso);
    reset <= not resetn;

    cpu : entity work.LH5801_core
        generic map (CLK_PER_POS => CPP, HA_DIV => 2560)
        port map (clk => clk, RESETn => resetn, wWAIT => '0', BRQ => '0', NMI => '0', MI => '0',
                  BFI => '1', HIN => '0', INN => x"00", D_in => d_in, pOS => pos, HA => open,
                  AD => ad, ME0 => me0, ME1 => me1, RWn => rwn, D_out => d_out, D_oe => d_oe,
                  OD => open, H => open, PU => pu, PV => pv, DISP => open, OPF => open,
                  BAK => open, BFO => open, Pphi => open, InstEnd => open, CycEnd => open,
                  HALT => open, REG => open);

    dut : entity work.microsd1500
        generic map (IMAGES => IMAGES)
        port map (clk => clk, RESET => reset, PHI_OS => pos, AD => ad, DI => d_out,
                  DO => mod_do, DOE => mod_oe, ME1 => me1, RW => rwn, DME0 => me0,
                  PV => pv, PU => pu, INT_O => open,
                  sd_clk => sclk, sd_cs_n => cs_n, sd_mosi => mosi, sd_miso => miso_01);

    card : entity work.sd_card_model
        generic map (CARD => card_t'val(KIND), FAULT => FAULT, SKIP => SKIP, SECTORS => SECTORS,
                     IMAGE => IMAGE, DUMP => DUMP)
        port map (cs_n, sclk, mosi, miso, dump_req);

    process (all)
        variable a : natural;
    begin
        d_in <= x"FF";
        if mod_oe = '1' then
            d_in <= mod_do;
        elsif rwn = '1' and me0 = '1' and not is_x(ad) then
            a := to_integer(unsigned(ad));
            if a >= 16#C000# then d_in <= ROM_MEM(a);
            elsif a >= 16#7000# and a <= 16#77FF# then d_in <= ram(a);
            end if;
        end if;
    end process;

    process (clk)
        variable a : natural;
    begin
        if rising_edge(clk) then
            out_strobe <= '0';
            wr_q <= d_oe and not rwn and (me0 or me1);
            if poke = '1' then
                ram(poke_a) <= poke_d;
            elsif resetn = '1' and d_oe = '1' and rwn = '0' and not is_x(ad) then
                a := to_integer(unsigned(ad));
                if me0 = '1' then
                    if a >= 16#7000# and a <= 16#77FF# then ram(a) <= d_out;
                    else report "write outside the RAM: " & to_hstring(ad) severity error; end if;
                elsif me1 = '1' and ad = x"D000" and wr_q = '0' then
                    out_strobe <= '1';
                    out_byte   <= d_out;
                end if;
            end if;
        end if;
    end process;

    process
        file fs, fo : text;
        variable l, o : line;
        variable c, sp : character;
        variable n, got : natural;
        variable want, b : std_logic_vector(7 downto 0);
        variable nm : string(1 to 11);
        variable fails : natural := 0;

        procedure check(ok : boolean; msg : string) is
        begin
            if not ok then fails := fails + 1; report "FAIL: " & msg severity error; end if;
        end procedure;
        procedure put(a, v : natural) is
        begin
            poke_a <= a; poke_d <= std_logic_vector(to_unsigned(v, 8)); poke <= '1';
            wait until rising_edge(clk); wait for 1 ns; poke <= '0';
        end procedure;
        -- Reads a name of 11 characters ('_' = space) to the RAM at a
        procedure name(a : natural) is
        begin
            read(l, sp); read(l, nm);
            for i in 1 to 11 loop
                c := nm(i);
                if c = '_' then c := ' '; end if;
                put(a + i - 1, character'pos(c));
            end loop;
        end procedure;
        -- Runs command code with the count reps, collecting the output in o
        procedure run(code, reps : natural; want : std_logic_vector(7 downto 0); msg : string) is
            variable neg : natural := (65536 - reps) mod 65536;
            variable t0  : time;
        begin
            got := 0;
            put(16#7102#, neg / 256); put(16#7103#, neg mod 256); put(16#7101#, 16#EE#);
            put(16#7100#, code);
            t0 := now;
            loop
                wait until rising_edge(clk); wait for 1 ns;
                if out_strobe = '1' then
                    got := got + 1; hwrite(o, out_byte);
                end if;
                exit when ram(16#7100#) = x"00";
                if now - t0 > 20 sec then check(false, msg & ": stuck"); exit; end if;
            end loop;
            for i in 1 to 500 loop wait until rising_edge(clk); end loop;    -- the write of MCMD ends
            check(ram(16#7101#) = want, msg & ": err=" & to_hstring(ram(16#7101#)) & " expected " & to_hstring(want));
        end procedure;
        procedure reads(code, size : natural; msg : string) is
        begin
            read(l, n); hread(l, want);
            run(code, n + 1, want, msg);
            if want = x"00" then n := n + 1; end if;
            check(got = n * size, msg & ": " & integer'image(got) & " bytes, expected " & integer'image(n * size));
            writeline(fo, o);
        end procedure;
    begin
        for i in 1 to 20 loop wait until rising_edge(clk); end loop;
        wait for 1 ns; resetn <= '1';
        put(16#7100#, 16#FF#);                        -- the program clears it when ready
        wait until ram(16#7100#) = x"00";
        for i in 1 to 500 loop wait until rising_edge(clk); end loop;
        file_open(fs, SCRIPT, read_mode);
        file_open(fo, OUTPUT, write_mode);
        while not endfile(fs) loop
            readline(fs, l);
            read(l, c);
            case c is
                when 'M' => hread(l, want); run(1, 1, want, "mount");
                when 'O' =>
                    name(16#7108#); hread(l, want); run(2, 1, want, "open " & nm);
                    if want = x"00" then
                        read(l, n);
                        check(unsigned(ram(16#7104#)) & unsigned(ram(16#7105#)) & unsigned(ram(16#7106#))
                              & unsigned(ram(16#7107#)) = n, "size of " & nm);
                    end if;
                when 'R' => reads(3, 1, "read");
                when 'C' => hread(l, want); run(4, 1, want, "close");
                when 'L' => hread(l, want); run(5, 1, want, "list");
                when 'N' => reads(6, 15, "next");
                when 'F' => name(16#7108#); hread(l, want); run(7, 1, want, "new " & nm);
                when 'W' =>                                  -- W count err data
                    read(l, n); hread(l, want);
                    read(l, sp);
                    for i in 0 to n - 1 loop
                        hread(l, b); put(16#7200# + i, to_integer(unsigned(b)));
                    end loop;
                    run(8, n, want, "write");
                when 'E' => hread(l, want); run(9, 1, want, "end of the new file");
                when 'A' => hread(l, want); run(10, 1, want, "abort");
                when 'D' =>
                    name(16#7108#); hread(l, want); run(11, 1, want, "delete " & nm);
                    if want = x"00" then
                        read(l, n);
                        check(unsigned(ram(16#7104#)) = n, "files deleted by " & nm);
                    end if;
                when 'V' =>
                    name(16#7108#); name(16#7120#); hread(l, want); run(12, 1, want, "rename to " & nm);
                when others => check(false, "bad script line");
            end case;
            exit when fails > 0;
        end loop;
        file_close(fo);
        dump_req <= '1';
        wait for 1 us;
        report "TIME " & time'image(now);
        if fails = 0 then report "RESULT PASS"; else report "RESULT FAIL"; end if;
        finish;
    end process;
end architecture;
