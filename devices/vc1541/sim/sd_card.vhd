-- SPDX-License-Identifier: GPL-3.0-or-later
-- sd_card: model of an SD card in SPI mode over a file. It checks the CRC of commands and data, the
-- clock rate before the end of the start sequence, and the 74 clocks at the start.
-- The file is read at the start. save = '1' writes it to FILE_OUT.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sd_card is
    generic (
        FILE_IN, FILE_OUT : string;
        BLOCKS   : positive := 3072;
        KIND     : natural  := 2;                        -- 0: version 1 card, 1: SDSC version 2, 2: SDHC
        FAIL_WR  : integer  := -1                        -- a write of this block gives a write error
    );
    port (cs_n, sck, mosi : in std_logic; miso : out std_logic := '1'; present, save : in std_logic;
          nrd, nwr, bad : out natural := 0);
end entity;

architecture sim of sd_card is
    type bin is file of character;
begin
    process
        type mem_t is array (natural range <>) of character;
        type mem_p is access mem_t;
        variable m : mem_p;
        file f : bin;
        variable b, cmd, r1, clocks, polls, blk, vrd, vwr, vbad : natural := 0;
        variable crc_on, app, idle, isinit : boolean := false;
        variable a : unsigned(31 downto 0);
        variable c7 : unsigned(6 downto 0);
        variable c16 : unsigned(15 downto 0);
        variable tfall : time := 0 ns;
        variable v : std_logic_vector(7 downto 0);
        variable off : boolean;
        procedure oops (t : string) is begin vbad := vbad + 1; bad <= vbad; report "FAIL: sd_card: " & t severity warning; end procedure;
        -- exchange one byte. off = card deselected or removed
        procedure x (o : natural; i : out natural) is
            variable t, q : std_logic_vector(7 downto 0); variable z : std_logic;
        begin
            i := 255; t := std_logic_vector(to_unsigned(o, 8));
            for k in 7 downto 0 loop
                miso <= t(k);
                wait until rising_edge(sck) or cs_n = '1' or present = '0';
                if cs_n = '1' or present = '0' then off := true; miso <= '1'; return; end if;
                if not isinit and now - tfall < 1.24 us then oops("clock faster than 400 kHz"); end if;
                q(k) := mosi;
                z := c7(6) xor mosi; c7 := c7(5 downto 3) & (c7(2) xor z) & c7(1 downto 0) & z;
                z := c16(15) xor mosi; c16 := c16(14 downto 12) & (c16(11) xor z) & c16(10 downto 5) & (c16(4) xor z) & c16(3 downto 0) & z;
                wait until falling_edge(sck) or cs_n = '1' or present = '0';
                if cs_n = '1' or present = '0' then off := true; miso <= '1'; return; end if;
                tfall := now;
                miso <= 'X'; wait for 14 ns;             -- output delay of a card
            end loop;
            i := to_integer(unsigned(q));
        end procedure;
        procedure crc_out (n : natural) is               -- CRC-16 of the block at m(n)
            variable z : std_logic; variable y : std_logic_vector(7 downto 0);
        begin
            c16 := (others => '0');
            for i in n to n + 511 loop
                y := std_logic_vector(to_unsigned(character'pos(m(i)), 8));
                for k in 7 downto 0 loop
                    z := c16(15) xor y(k); c16 := c16(14 downto 12) & (c16(11) xor z) & c16(10 downto 5) & (c16(4) xor z) & c16(3 downto 0) & z;
                end loop;
            end loop;
        end procedure;
        variable ch : character; variable base, i0, d1, d2 : natural; variable w : mem_t(0 to 511); variable crc : unsigned(15 downto 0);
    begin
        m := new mem_t(0 to BLOCKS * 512 - 1);
        m.all := (others => character'val(0));
        file_open(f, FILE_IN, read_mode); i0 := 0;
        while not endfile(f) and i0 < BLOCKS * 512 loop read(f, m(i0)); i0 := i0 + 1; end loop;
        file_close(f);
        loop
            off := false; miso <= '1';
            if save = '1' then
                file_open(f, FILE_OUT, write_mode);
                for i in m'range loop write(f, m(i)); end loop;
                file_close(f); wait until save = '0';
            end if;
            if cs_n /= '0' or present = '0' then
                wait until cs_n = '0' or rising_edge(sck) or present'event or save = '1';
                if present = '0' then clocks := 0; isinit := false; idle := false; crc_on := false;
                elsif cs_n = '1' and rising_edge(sck) then clocks := clocks + 1; end if;
                next;
            end if;
            x(255, b); next when off or b / 64 /= 1;
            -- a command: the CRC starts with the byte just read
            cmd := b mod 64; c7 := (others => '0'); v := std_logic_vector(to_unsigned(b, 8));
            for k in 7 downto 0 loop c7 := c7(5 downto 3) & (c7(2) xor c7(6) xor v(k)) & c7(1 downto 0) & (c7(6) xor v(k)); end loop;
            for i in 0 to 3 loop x(255, b); a := a(23 downto 0) & to_unsigned(b, 8); end loop;
            i0 := to_integer(c7); x(255, b); next when off;
            if (crc_on or cmd = 0 or cmd = 8) and b /= i0 * 2 + 1 then oops("CRC of command " & integer'image(cmd)); end if;
            if cmd = 0 and clocks < 74 then oops("only " & integer'image(clocks) & " clocks before CMD0"); end if;
            x(255, b);                                    -- the answer comes some bytes later
            r1 := 0; if idle then r1 := 1; end if;
            case cmd is
                when 0  => idle := true; isinit := false; polls := 0; x(1, b);
                when 8  =>
                    if KIND = 0 then x(5, b);
                    else x(r1, b); x(0, b); x(0, b); x(to_integer(a(11 downto 8)), b); x(to_integer(a(7 downto 0)), b); end if;
                when 59 => crc_on := a(0) = '1'; x(r1, b);
                when 55 => app := true; x(r1, b);
                when 41 =>
                    if not app then oops("CMD41 without CMD55"); end if; app := false;
                    if KIND = 2 and a(30) = '0' then oops("ACMD41 without HCS"); end if;
                    polls := polls + 1; if polls = 3 then idle := false; end if;
                    if idle then x(1, b); else x(0, b); isinit := true; end if;
                when 58 => x(r1, b); if KIND = 2 then x(16#C0#, b); else x(16#80#, b); end if; x(255, b); x(128, b); x(0, b);
                when 16 => if a /= 512 then oops("block length"); end if; x(r1, b);
                when 17 | 24 =>
                    blk := to_integer(a(26 downto 0)); if KIND /= 2 then blk := blk / 512; end if;
                    if idle or blk >= BLOCKS then x(16#20#, b);
                    elsif cmd = 17 then
                        x(0, b); x(255, b); x(255, b); x(254, b); base := blk * 512;
                        for i in 0 to 511 loop x(character'pos(m(base + i)), b); exit when off; end loop;
                        if not off then
                            crc_out(base); crc := c16;
                            x(to_integer(crc(15 downto 8)), b); x(to_integer(crc(7 downto 0)), b); vrd := vrd + 1; nrd <= vrd;
                        end if;
                    else
                        x(0, b); loop x(255, b); exit when off or b = 254; end loop; c16 := (others => '0');
                        for i in 0 to 511 loop x(255, b); w(i) := character'val(b); exit when off; end loop;
                        crc := c16; x(255, d1); x(255, d2); next when off;
                        if d1 * 256 + d2 /= to_integer(crc) then oops("CRC of a written block"); x(16#0B#, b);
                        elsif blk = FAIL_WR then x(16#0D#, b);
                        else
                            for i in 0 to 511 loop m(blk * 512 + i) := w(i); end loop; vwr := vwr + 1; nwr <= vwr;
                            x(16#05#, b); for i in 0 to 5 loop x(0, b); end loop;
                        end if;
                    end if;
                when others => x(4, b); oops("command " & integer'image(cmd));
            end case;
        end loop;
    end process;
end architecture;
