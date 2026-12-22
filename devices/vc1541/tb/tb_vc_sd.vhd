-- SPDX-License-Identifier: GPL-3.0-or-later
-- Test of vc_sd with the card model. It copies block 2048 to block 2561, adding 1 to each byte, then
-- tests a card that is removed, put back, and a write error. Run: tools/test.sh sd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vc_sd is generic (KIND : natural := 2; IMG : string; OUTF : string); end entity;

architecture sim of tb_vc_sd is
    signal clk, rst, present : std_logic := '1';
    signal done : boolean := false;
    signal rd, wr, busy, err, we, cs, sck, mosi, miso, save : std_logic := '0';
    signal lba : std_logic_vector(17 downto 0) := (others => '0');
    signal a : std_logic_vector(8 downto 0) := (others => '0');
    signal d, q : std_logic_vector(7 downto 0) := x"00";
    signal nrd, nwr, bad : natural;
begin
    clk <= not clk after 18.518 ns when not done;
    u : entity work.vc_sd generic map (27000000, 2700) port map (clk, rst, rd, wr, lba, busy, err, a, d, we, q, sck, cs, mosi, miso);
    c : entity work.sd_card generic map (IMG, OUTF, 3072, KIND, 2570) port map (cs, sck, mosi, miso, present, save, nrd, nwr, bad);
    process
        procedure tick is begin wait until rising_edge(clk); end procedure;
        procedure go (w : boolean; n : natural) is
        begin
            lba <= std_logic_vector(to_unsigned(n, 18)); if w then wr <= '1'; else rd <= '1'; end if;
            tick; wr <= '0'; rd <= '0'; tick; tick; if busy = '1' then wait until busy = '0'; end if; tick;
        end procedure;
        procedure chk (ok : boolean; name : string) is
        begin if ok then report "PASS: " & name severity note; else report "FAIL: " & name severity error; end if; end procedure;
        variable t : time; variable same : boolean := true; variable first : integer;
    begin
        tick; tick; rst <= '0'; tick;
        go(false, 0); chk(err = '0', "start and read block 0");
        a <= (others => '0'); tick; tick; tick; chk(q = x"56", "block 0 starts with V");
        t := now; go(false, 2048); chk(err = '0', "read block 2048 in " & time'image(now - t));
        for i in 0 to 511 loop
            a <= std_logic_vector(to_unsigned(i, 9)); tick; tick; tick;
            d <= std_logic_vector(unsigned(q) + 1); we <= '1'; tick; we <= '0'; tick;
        end loop;
        go(true, 2561); chk(err = '0' and nwr = 1, "write block 2561");
        go(true, 2570); chk(err = '1', "write error is reported");
        go(false, 2561); chk(err = '0', "the card starts again after an error");
        go(false, 200000); chk(err = '1', "block outside the card");
        present <= '0'; go(false, 0); chk(err = '1', "no card");
        present <= '1'; wait for 10 us; go(false, 0); chk(err = '0', "card put back");
        chk(bad = 0, "no protocol error seen by the card");
        save <= '1'; wait for 1 us; report "END:" severity note; done <= true; wait;
    end process;
end architecture;
