-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================
-- Simulation model of a microSD card in SPI mode. Not synthesizable.
--
-- It checks what the host does and reports breaches with severity error:
-- 74 wake-up clocks, command CRC7, SCLK limits, command order.
-- Sector n, byte i holds sector_byte(n, i) until it is written. With IMAGE,
-- the contents come from a text file instead: one line per sector that is not
-- all zero, "<sector number> <1024 hex digits>". Other sectors read as zero
-- until they are written. SECTORS is the number of lines plus the room for new
-- ones. With DUMP, a rise of dump_req writes the sectors in the same format.
--
-- FAULT acts once (1 to 7), after SKIP chances, or always (8 and up):
--   1 bad CRC on a read         2 error token on a read
--   3 write rejected            4 CMD13 reports an error
--   5 read command refused      6 no read token until CS rises
--   7 write busy until CS rises, then ready
--   8 ACMD41 never finishes     9 bad CMD8 echo
-- ============================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package sd_model_pkg is
    type card_t is (SDHC, SDSC_V2, SDSC_V1, ABSENT);
    function sector_byte(lba, i : natural) return std_logic_vector;
end package;
package body sd_model_pkg is
    function sector_byte(lba, i : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned((lba * 37 + i * 5 + i / 256 * 11 + 3) mod 256, 8));
    end function;
end package body;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sd_pkg.all;
use work.sd_model_pkg.all;
use std.textio.all;

entity sd_card_model is
    generic (
        CARD    : card_t  := SDHC;
        FAULT   : natural := 0;
        SKIP    : natural := 0;
        SECTORS : positive := 64;                      -- size of the store
        IMAGE   : string := "";
        DUMP    : string := ""
    );
    port (
        cs_n : in  std_logic;
        sclk : in  std_logic;
        mosi : in  std_logic;
        miso : out std_logic;
        dump_req : in std_logic := '0'
    );
end entity;

architecture sim of sd_card_model is
begin
    present : if CARD /= ABSENT generate
        process
            type mem_t is array (natural range <>) of std_logic_vector(7 downto 0);
            type mode_t is (M_CMD, M_READ, M_WAIT_TOKEN, M_WDATA, M_BUSY);
            variable mem      : mem_t(0 to SECTORS * 512 - 1);
            type lbas_t is array (0 to SECTORS - 1) of natural;
            variable lbas     : lbas_t := (others => 0);
            variable used     : natural := SECTORS;
            file     f        : text;
            variable ln       : line;
            variable b8       : std_logic_vector(7 downto 0);

            -- Place of a sector in the store, or SECTORS if it is not there
            impure function slot(n : natural) return natural is
            begin
                if IMAGE = "" then
                    if n < SECTORS then return n; end if;
                else
                    for i in 0 to used - 1 loop
                        if lbas(i) = n then return i; end if;
                    end loop;
                end if;
                return SECTORS;
            end function;
            variable q        : mem_t(0 to 1023);          -- bytes to send
            variable q_n, q_i : natural := 0;
            variable mode     : mode_t := M_CMD;
            variable cmd      : mem_t(0 to 5);
            variable cmd_n    : natural := 0;
            variable wbuf     : mem_t(0 to 513);
            variable w_n      : natural := 0;
            variable w_lba    : natural := 0;
            variable busy_n   : natural := 0;
            variable wake     : natural := 0;
            variable spi_mode, idle, acmd, crc_on : boolean := false;
            variable polls    : natural := 0;
            variable fault_on : boolean := true;
            variable skips    : natural := SKIP;
            variable status   : std_logic_vector(7 downto 0) := x"00";
            variable sh_in, sh_out : std_logic_vector(7 downto 0) := x"FF";
            variable bitn     : natural := 0;
            variable t_rise   : time := 0 ns;

            procedure put(b : std_logic_vector(7 downto 0)) is
            begin
                q(q_n) := b; q_n := q_n + 1;
            end procedure;

            impure function fault_is(n : natural) return boolean is
            begin
                if FAULT = n and fault_on and skips > 0 then
                    skips := skips - 1;
                elsif FAULT = n and fault_on then
                    if n < 8 then fault_on := false; end if;
                    return true;
                end if;
                return false;
            end function;

            impure function r1(extra : std_logic_vector(7 downto 0) := x"00")
                return std_logic_vector is
                variable v : std_logic_vector(7 downto 0) := extra;
            begin
                if idle then v(0) := '1'; end if;
                return v;
            end function;

            procedure do_command is
                variable idx : natural := to_integer(unsigned(cmd(0)(5 downto 0)));
                variable arg : std_logic_vector(31 downto 0) := cmd(1) & cmd(2) & cmd(3) & cmd(4);
                variable c   : std_logic_vector(6 downto 0) := (others => '0');
                variable was_acmd : boolean := acmd;
                variable c16 : std_logic_vector(15 downto 0) := (others => '0');
                variable n   : natural;
                variable ok  : boolean;
                variable b   : std_logic_vector(7 downto 0);
            begin
                for i in 0 to 4 loop c := crc7_byte(c, cmd(i)); end loop;
                -- CMD0 and CMD8 always need the CRC, the others only after CMD59
                assert cmd(5) = c & '1' or not (crc_on or idx = 0 or idx = 8)
                    report "MODEL: wrong command CRC7, CMD" & integer'image(idx) severity error;
                acmd := false;
                q_n := 0; q_i := 0;
                put(x"FF"); put(x"FF");                     -- NCR
                if idx = 0 then
                    assert wake >= 74 report "MODEL: fewer than 74 wake-up clocks" severity error;
                    spi_mode := true; idle := true; polls := 0; crc_on := false; status := x"00";
                    put(x"01");
                elsif not spi_mode then
                    q_n := 0;
                elsif idx = 8 then
                    if CARD = SDSC_V1 then put(r1(x"04"));
                    else
                        put(r1); put(x"00"); put(x"00"); put(x"01");
                        if fault_is(9) then put(x"55"); else put(arg(7 downto 0)); end if;
                    end if;
                elsif idx = 59 then
                    crc_on := arg(0) = '1'; put(r1);
                elsif idx = 55 then
                    acmd := true; put(r1);
                elsif idx = 41 and was_acmd then
                    assert (arg(30) = '1') = (CARD /= SDSC_V1) report "MODEL: wrong HCS bit" severity error;
                    polls := polls + 1;
                    if polls > 3 and not fault_is(8) then idle := false; end if;
                    put(r1);
                elsif idx = 58 then
                    put(r1);
                    if CARD = SDHC then put(x"C0"); else put(x"80"); end if;
                    put(x"FF"); put(x"80"); put(x"00");
                elsif idx = 13 then
                    put(r1);
                    if fault_is(4) then put(x"04"); else put(status); end if;
                elsif idle then
                    put(r1(x"04"));
                elsif idx = 16 then
                    assert arg = x"00000200" report "MODEL: block length" severity error;
                    put(r1);
                elsif idx = 17 or idx = 24 then
                    n  := to_integer(unsigned(arg(30 downto 0)));
                    ok := true;
                    if CARD /= SDHC then
                        ok := n mod 512 = 0;
                        n  := n / 512;
                    end if;
                    if not ok or (slot(n) = SECTORS and (IMAGE = "" or (idx = 24 and used = SECTORS)))
                        or (idx = 17 and fault_is(5)) then
                        put(x"40");
                    elsif idx = 24 then
                        put(r1); w_lba := n; mode := M_WAIT_TOKEN;
                    else
                        put(r1); put(x"FF"); put(x"FF"); put(x"FF");
                        if fault_is(6) then
                            mode := M_READ;                 -- silent until CS rises
                        elsif fault_is(2) then
                            put(x"08");
                        else
                            put(x"FE");
                            for i in 0 to 511 loop
                                b := x"00";
                                if slot(n) < SECTORS then b := mem(slot(n) * 512 + i); end if;
                                put(b); c16 := crc16_byte(c16, b);
                            end loop;
                            if fault_is(1) then c16(3) := not c16(3); end if;
                            put(c16(15 downto 8)); put(c16(7 downto 0));
                        end if;
                    end if;
                else
                    put(r1(x"04"));
                    report "MODEL: unexpected CMD" & integer'image(idx) severity error;
                end if;
            end procedure;

            procedure got_byte(b : std_logic_vector(7 downto 0)) is
                variable c16 : std_logic_vector(15 downto 0) := (others => '0');
            begin
                case mode is
                    when M_CMD =>
                        if cmd_n > 0 or b(7 downto 6) = "01" then
                            cmd(cmd_n) := b; cmd_n := cmd_n + 1;
                            if cmd_n = 6 then cmd_n := 0; do_command; end if;
                        end if;
                    when M_READ => null;
                    when M_WAIT_TOKEN =>
                        if b = x"FE" then mode := M_WDATA; w_n := 0;
                        else assert b = x"FF" report "MODEL: bad write token" severity error;
                        end if;
                    when M_WDATA =>
                        wbuf(w_n) := b; w_n := w_n + 1;
                        if w_n = 514 then
                            for i in 0 to 513 loop c16 := crc16_byte(c16, wbuf(i)); end loop;
                            q_n := 0; q_i := 0; mode := M_CMD;
                            if crc_on and c16 /= x"0000" then
                                report "MODEL: wrong write CRC16" severity error;
                                put(x"EB");
                            elsif fault_is(3) then
                                put(x"ED");
                            else
                                put(x"E5");
                                if slot(w_lba) = SECTORS then lbas(used) := w_lba; used := used + 1; end if;
                                for i in 0 to 511 loop mem(slot(w_lba) * 512 + i) := wbuf(i); end loop;
                                mode := M_BUSY; busy_n := 20;
                                if fault_is(7) then busy_n := natural'high; end if;
                            end if;
                        end if;
                    when M_BUSY =>
                        if q_i >= q_n then
                            if busy_n = 0 then mode := M_CMD; else busy_n := busy_n - 1; end if;
                        end if;
                end case;
            end procedure;

            procedure dump_store is
                file     o  : text;
                variable lo : line;
            begin
                file_open(o, DUMP, write_mode);
                for i in 0 to used - 1 loop
                    write(lo, lbas(i)); write(lo, ' ');
                    for j in 0 to 511 loop hwrite(lo, mem(i * 512 + j)); end loop;
                    writeline(o, lo);
                end loop;
                file_close(o);
            end procedure;

            impure function next_byte return std_logic_vector is
            begin
                if q_i < q_n then q_i := q_i + 1; return q(q_i - 1); end if;
                if mode = M_BUSY and busy_n > 0 then return x"00"; end if;
                return x"FF";
            end function;
        begin
            if IMAGE = "" then
                for n in 0 to SECTORS - 1 loop
                    for i in 0 to 511 loop mem(n * 512 + i) := sector_byte(n, i); end loop;
                end loop;
            else
                used := 0;
                file_open(f, IMAGE, read_mode);
                while not endfile(f) loop
                    readline(f, ln);
                    assert used < SECTORS report "MODEL: image too large" severity failure;
                    read(ln, lbas(used));
                    for i in 0 to 511 loop hread(ln, b8); mem(used * 512 + i) := b8; end loop;
                    used := used + 1;
                end loop;
                file_close(f);
            end if;
            miso <= 'H';
            loop
                wait on sclk, cs_n, dump_req;
                if dump_req'event and dump_req = '1' and DUMP /= "" then dump_store; end if;
                if cs_n'event then
                    bitn := 0; cmd_n := 0; q_n := 0; q_i := 0; sh_out := x"FF";
                    mode := M_CMD;
                    if cs_n = '0' then miso <= '1'; else miso <= 'H' after 10 ns; end if;
                elsif cs_n = '1' then
                    if rising_edge(sclk) and mosi = '1' then wake := wake + 1; end if;
                elsif rising_edge(sclk) then
                    if idle or not spi_mode then
                        assert now - t_rise >= 2500 ns report "MODEL: SCLK above 400 kHz in start-up" severity error;
                    else
                        assert now - t_rise >= 40 ns report "MODEL: SCLK above 25 MHz" severity error;
                    end if;
                    t_rise := now;
                    sh_in := sh_in(6 downto 0) & to_x01(mosi);
                    bitn := bitn + 1;
                elsif falling_edge(sclk) then
                    if bitn = 8 then
                        bitn := 0;
                        got_byte(sh_in);
                        sh_out := next_byte;
                    else
                        sh_out := sh_out(6 downto 0) & '1';
                    end if;
                    miso <= sh_out(7) after 14 ns;          -- slowest allowed output
                end if;
            end loop;
        end process;
    end generate;

    absent_card : if CARD = ABSENT generate
        miso <= 'H';
    end generate;
end architecture;
