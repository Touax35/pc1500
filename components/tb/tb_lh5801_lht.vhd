-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 Lionel Tchernatinsky mailto:lionel@tchernatins.ky

--------------------------------------------------------------------------------
-- tb_lh5801_lht: runs the cases of one .lht file against the LH5801 chip
-- (LH5801_core: the cpu5801 core with the pOS clock, the bus cycle, WAIT and
-- the timer tick).
--
-- The .lht file is first converted by tools/lht2stim.py; the generic STIM
-- names the converted file. The rules are those of the C runner in
-- sail5801/test/runner: the whole register state (the REG debug port) and both
-- complete 64K memories ME0 and ME1 must equal the expected images, and an
-- xfail case that passes counts as an error ("XPASS").
--
-- Unlike cpu5801's own testbench, the memory sits on the chip pins and sees
-- the real bus cycle (ME0, ME1, R/W, D_oe). Each case starts with a reset of
-- the chip (so the clock and bus phases are the same for each case), then
-- DIR loads the registers. One "step" is one instruction: it ends with the
-- machine cycle in which InstEnd is high (CycEnd marks the end of a cycle).
--------------------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use std.textio.all;

entity tb_lh5801_lht is
    generic (
        STIM  : string  := "work/logic.stim";
        V_REG : integer := 0              -- /= 0: the core has the V register forms
    );
end entity tb_lh5801_lht;

architecture tb of tb_lh5801_lht is

    ----------------------------------------------------------------------------
    -- The two memories and their expected images, shared between the bus
    -- model (CPU reads and writes) and the stimulus process (load, check).
    ----------------------------------------------------------------------------
    type byte_image is array (0 to 65535) of natural range 0 to 255;
    type image_pair is array (0 to 1) of byte_image;

    type memory_t is protected
    procedure clear;
    procedure load (me : natural; addr : natural; data : natural);
    procedure expect (me : natural; addr : natural; data : natural);
    procedure write (me : natural; addr : natural; data : natural);
    impure function read (me : natural; addr : natural) return natural;
    procedure check (name : string; variable bad : out natural);
  end protected;

    type     memory_t is protected body
    variable mem      : image_pair;
    variable expected : image_pair;

    procedure clear is
    begin
        for me in 0 to 1 loop
            for a in byte_image'range loop
                mem(me)(a)      := 0;
                expected(me)(a) := 0;
            end loop;
        end loop;
    end procedure;

    procedure load (me : natural; addr : natural; data : natural) is
    begin
        mem(me)(addr)      := data;
        expected(me)(addr) := data;
    end procedure;

    procedure expect (me : natural; addr : natural; data : natural) is
    begin
        expected(me)(addr) := data;
    end procedure;

    procedure write (me : natural; addr : natural; data : natural) is
    begin
        mem(me)(addr) := data;
    end procedure;

    impure function read (me : natural; addr : natural) return natural is
    begin
        return mem(me)(addr);
    end function;

    -- Counts the bytes that differ from the expected images and reports
    -- the first eight.
    procedure check (name : string; variable bad : out natural) is
        variable count : natural := 0;
    begin
        for me in 0 to 1 loop
            for a in byte_image'range loop
                if mem(me)(a) /= expected(me)(a) then
                    count := count + 1;
                    if count <= 8 then
                        report name & ": mem" & integer'image(me) & " " &
                               to_hstring(to_unsigned(a, 16)) & " expected " &
                               to_hstring(to_unsigned(expected(me)(a), 8)) & ", got " &
                               to_hstring(to_unsigned(mem(me)(a), 8))
                            severity note;
                    end if;
                end if;
            end loop;
        end loop;
        bad := count;
    end procedure;
  end protected body;

    shared variable memory : memory_t;

    -- Toggled whenever memory changes, so that the read process looks again.
    signal tb_loaded   : std_logic := '0';
    signal cpu_written : std_logic := '0';

    ----------------------------------------------------------------------------
    -- Chip connections
    ----------------------------------------------------------------------------
    constant CLK_PER_POS : positive := 8;

    signal CLK     : std_logic := '1';
    signal RESETn  : std_logic := '0';
    signal AD      : std_logic_vector(15 downto 0);
    signal D_In    : std_logic_vector(7 downto 0);
    signal D_Out   : std_logic_vector(7 downto 0);
    signal D_oe    : std_logic;
    signal RWn     : std_logic;
    signal ME0     : std_logic;
    signal ME1     : std_logic;
    signal InstEnd : std_logic;
    signal CycEnd  : std_logic;
    signal INN     : std_logic_vector(7 downto 0) := (others => '0');
    signal REG     : std_logic_vector(127 downto 0);
    signal DIRSet  : std_logic := '0';
    signal DIR     : std_logic_vector(127 downto 0) := (others => '0');

    signal Done : boolean := false;

    -- The first difference between two state vectors, field by field.
    function state_diff (got, exp : std_logic_vector(127 downto 0)) return string is
        type field_t is record
            name : string(1 to 2);
            high : natural;
            low  : natural;
        end record field_t;
        type field_list is array (natural range <>) of field_t;
        constant FIELDS : field_list := (
                                            ("A ", 7, 0), ("T ", 12, 8), ("S ", 31, 16), ("PC", 47, 32),
                                            ("X ", 63, 48), ("Y ", 79, 64), ("U ", 95, 80), ("V ", 111, 96));
    begin
        for i in FIELDS'range loop
            if got(FIELDS(i).high downto FIELDS(i).low) /= exp(FIELDS(i).high downto FIELDS(i).low) then
                return FIELDS(i).name & " expected " &
          to_hstring(exp(FIELDS(i).high downto FIELDS(i).low)) & ", got " &
          to_hstring(got(FIELDS(i).high downto FIELDS(i).low));
            end if;
        end loop;
        return "REG expected " & to_hstring(exp) & ", got " & to_hstring(got);
    end function;

begin

    CLK <= not CLK after 5 ns when not Done;

    uut : entity work.LH5801_core
        generic map (
            CLK_PER_POS => CLK_PER_POS,
            V_Register  => V_REG
        )
        port map (
            clk     => CLK,
            RESETn  => RESETn,
            wWAIT   => '0',
            BRQ     => '0',
            NMI     => '0',
            MI      => '0',
            BFI     => '0',
            HIN     => '0',
            INN     => INN,
            D_in    => D_In,
            pOS     => open,
            HA      => open,
            AD      => AD,
            ME0     => ME0,
            ME1     => ME1,
            RWn     => RWn,
            D_out   => D_Out,
            D_oe    => D_oe,
            OD      => open,
            H       => open,
            PU      => open,
            PV      => open,
            DISP    => open,
            OPF     => open,
            BAK     => open,
            BFO     => open,
            Pphi    => open,
            InstEnd => InstEnd,
            CycEnd  => CycEnd,
            HALT    => open,
            REG     => REG,
            DIRSet  => DIRSet,
            DIR     => DIR
        );

    ----------------------------------------------------------------------------
    -- Memory on the chip pins: combinational read while ME0 or ME1 is high and
    -- R/W is high, write on each clk while the chip drives a write cycle.
    -- ME1 selects the memory for reads and writes alike.
    ----------------------------------------------------------------------------
    process (AD, RWn, ME0, ME1, tb_loaded, cpu_written) is
        variable me : natural;
    begin
        me := 1 when ME1 = '1' else 0;
        if RWn = '0' or (ME0 = '0' and ME1 = '0') or is_x(AD) then
            D_In <= (others => '0');
        else
            D_In <= std_logic_vector(to_unsigned(memory.read(me, to_integer(unsigned(AD))), 8));
        end if;
    end process;

    process (CLK) is
        variable me : natural;
    begin
        if rising_edge(CLK) and RWn = '0' and D_oe = '1' and (ME0 = '1' or ME1 = '1') then
            me := 1 when ME1 = '1' else 0;
            memory.write(me, to_integer(unsigned(AD)), to_integer(unsigned(D_Out)));
            cpu_written <= not cpu_written;
        end if;
    end process;

    ----------------------------------------------------------------------------
    -- Stimulus: read the converted file, run each case, compare.
    ----------------------------------------------------------------------------
    process is
        file     stim_file : text open read_mode is STIM;
        variable L         : line;
        variable code      : character;
        variable space     : character;

        variable name     : line;
        variable skip     : line;
        variable xfail    : boolean;
        variable init     : std_logic_vector(127 downto 0);
        variable inport   : std_logic_vector(7 downto 0);
        variable expected : std_logic_vector(127 downto 0);
        variable steps    : natural;
        variable me       : natural;
        variable addr     : std_logic_vector(15 downto 0);
        variable data     : std_logic_vector(7 downto 0);

        variable ends, clocks, mem_bad : natural;
        variable problem               : line;

        variable passed, failed, xfailed, xpassed, skipped : natural := 0;
    begin
        while not endfile(stim_file) loop
            readline(stim_file, L);
            read(L, code);
            if L'length > 0 then
                read(L, space);
            end if;

            case code is
                when 'T' =>
                    deallocate(name);
                    deallocate(skip);
                    name   := new string'(L.all);
                    xfail  := false;
                    steps  := 1;
                    inport := (others => '0');
                    memory.clear;
                when 'K' =>
                    skip := new string'(L.all);
                when 'F' =>
                    xfail := true;
                when 'I' =>
                    hread(L, init);
                when 'E' =>
                    hread(L, expected);
                when 'S' =>
                    read(L, steps);
                when 'N' =>
                    hread(L, inport);
                when 'M' | 'X' =>
                    read(L, me);
                    read(L, space);
                    hread(L, addr);
                    read(L, space);
                    hread(L, data);
                    if code = 'M' then
                        memory.load(me, to_integer(unsigned(addr)), to_integer(unsigned(data)));
                    else
                        memory.expect(me, to_integer(unsigned(addr)), to_integer(unsigned(data)));
                    end if;

                when 'Z' =>
                    if skip /= null then
                        report "skip   " & name.all & " (" & skip.all & ")"
                            severity note;
                        skipped := skipped + 1;
                    else
                        -- Reset the chip, so that the clock, the timer divider and the
                        -- bus phases start the same way in each case. Then load the
                        -- state: the first enable of the core is 2 pOS periods away.
                        RESETn <= '0';
                        wait until falling_edge(CLK);
                        wait until falling_edge(CLK);
                        tb_loaded <= not tb_loaded;
                        INN       <= inport;
                        wait until falling_edge(CLK);
                        RESETn    <= '1';
                        wait until falling_edge(CLK);
                        DIR       <= init;
                        DIRSet    <= '1';
                        wait until falling_edge(CLK);
                        DIRSet    <= '0';

                        ends   := 0;
                        clocks := 0;
                        while ends < steps and clocks < 4 * CLK_PER_POS * 8 * steps loop
                            wait until rising_edge(CLK);
                            clocks := clocks + 1;
                            if CycEnd = '1' and InstEnd = '1' then
                                ends := ends + 1;
                            end if;
                        end loop;
                        -- The core has taken its new state on that edge.
                        wait until falling_edge(CLK);

                        deallocate(problem);
                        if ends < steps then
                            problem := new string'("no InstEnd after " & integer'image(clocks) & " clocks");
                        elsif REG /= expected then
                            problem := new string'(state_diff(REG, expected));
                        end if;
                        memory.check(name.all, mem_bad);
                        if problem = null and mem_bad > 0 then
                            problem := new string'(integer'image(mem_bad) & " memory byte(s) differ");
                        end if;

                        if xfail and problem /= null then
                            xfailed := xfailed + 1;
                        elsif xfail then
                            report "XPASS  " & name.all & ": passes now, remove 'xfail'"
                                severity warning;
                            xpassed := xpassed + 1;
                        elsif problem /= null then
                            report "FAIL   " & name.all & ": " & problem.all
                                severity warning;
                            failed := failed + 1;
                        else
                            passed := passed + 1;
                        end if;
                    end if;

                when others =>
                    report STIM & ": bad record '" & code & "'"
                        severity failure;
            end case;
        end loop;

        report STIM & ": " & integer'image(passed) & " passed, " &
               integer'image(failed) & " failed, " & integer'image(xfailed) & " xfail, " &
               integer'image(xpassed) & " xpass, " & integer'image(skipped) & " skipped"
            severity note;
        Done <= true;
        assert failed = 0 and xpassed = 0
            report STIM & ": FAILED"
            severity failure;
        wait;
    end process;

end architecture tb;
