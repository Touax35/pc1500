-- SPDX-License-Identifier: GPL-3.0-or-later
-- Checks pc1500_xram (both read modes) against the map of the Sail model with XRAM=1.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_pc1500_xram is
    generic (INIT_FILE : string := ""; S0_SHADOW : boolean := false);   -- with a file: the byte at address A must be (7 * A + 3) mod 256
end entity;

architecture sim of tb_pc1500_xram is
    signal clk : std_logic := '0';
    signal y0, y2, dme0, odn, rwn : std_logic := '1';
    signal ad  : std_logic_vector(15 downto 0) := (others => '0');
    signal di  : std_logic_vector(7 downto 0) := (others => '0');
    signal do_a, do_b : std_logic_vector(7 downto 0);
    signal oe_a, oe_b : std_logic;
    signal done : boolean := false;
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 5 ns when not done;

    a : entity work.pc1500_xram generic map (REG_READ => false, INIT_FILE => INIT_FILE, S0_SHADOW => S0_SHADOW)
        port map (clk, y0, y2, dme0, odn, rwn, ad, di, do_a, oe_a);
    b : entity work.pc1500_xram generic map (REG_READ => true, INIT_FILE => INIT_FILE, S0_SHADOW => S0_SHADOW)
        port map (clk, y0, y2, dme0, odn, rwn, ad, di, do_b, oe_b);

    process
        -- The board: Y0 low for AD15:14 = 00, Y2 low for 10, and DME0 high in ME0.
        procedure cycle(a_in : natural; me0 : std_logic; wr : boolean; d : std_logic_vector(7 downto 0)) is
            variable v : std_logic_vector(15 downto 0) := std_logic_vector(to_unsigned(a_in, 16));
        begin
            ad <= v; dme0 <= me0; di <= d;
            y0 <= '1'; y2 <= '1';
            if v(15 downto 14) = "00" then y0 <= '0'; end if;
            if v(15 downto 14) = "10" then y2 <= '0'; end if;
            if wr then rwn <= '0'; odn <= '1'; else rwn <= '1'; odn <= '0'; end if;
            for i in 1 to 4 loop wait until rising_edge(clk); end loop;
            wait for 1 ns;
            if wr then rwn <= '1'; odn <= '1'; wait until rising_edge(clk); end if;
        end procedure;

        procedure expect_ram(a_in : natural; d : std_logic_vector(7 downto 0); what : string) is
        begin
            cycle(a_in, '1', false, x"00");
            checks <= checks + 1;
            if oe_a /= '1' or oe_b /= '1' or do_a /= d or do_b /= d then
                fails <= fails + 1;
                report "FAIL " & what & " at " & integer'image(a_in) severity error;
            end if;
            wait for 1 ns;
        end procedure;

        procedure expect_none(a_in : natural; me0 : std_logic; what : string) is
        begin
            cycle(a_in, me0, false, x"00");
            checks <= checks + 1;
            if oe_a /= '0' or oe_b /= '0' then
                fails <= fails + 1;
                report "FAIL " & what & " at " & integer'image(a_in) & " answers" severity error;
            end if;
            wait for 1 ns;
        end procedure;

        procedure put(a_in : natural; d : std_logic_vector(7 downto 0)) is
        begin cycle(a_in, '1', true, d); end procedure;

        type nat_arr is array (natural range <>) of natural;
        constant ram_addr : nat_arr := (16#0000#, 16#0001#, 16#2345#, 16#3FFF#,
                                        16#4800#, 16#4FFF#, 16#5000#, 16#5FFF#, 16#6000#, 16#6FFF#,
                                        16#8000#, 16#8001#, 16#A5A5#, 16#BFFF#);
        constant gap_addr : nat_arr := (16#7000#, 16#7600#, 16#7FFF#,
                                        16#C000#, 16#E000#, 16#FFFF#);
    begin
        wait for 50 ns;
        -- preload: the file gives the bytes before any write
        if INIT_FILE'length > 0 then
            for i in ram_addr'range loop
                expect_ram(ram_addr(i), std_logic_vector(to_unsigned((7 * ram_addr(i) + 3) mod 256, 8)), "preload");
            end loop;
            expect_ram(16#47FF# + 1, std_logic_vector(to_unsigned((7 * 16#4800# + 3) mod 256, 8)), "preload");
            if not S0_SHADOW then expect_none(16#47FF#, '1', "preload gap"); end if;
        end if;
        -- every RAM address holds its own value
        for i in ram_addr'range loop
            put(ram_addr(i), std_logic_vector(to_unsigned(16#11# * (i + 1) mod 256, 8)));
        end loop;
        for i in ram_addr'range loop
            expect_ram(ram_addr(i), std_logic_vector(to_unsigned(16#11# * (i + 1) mod 256, 8)), "RAM");
        end loop;
        -- areas that are not XRAM: no answer, and a write there changes nothing
        for i in gap_addr'range loop
            expect_none(gap_addr(i), '1', "gap");
            put(gap_addr(i), x"EE");
        end loop;
        for i in ram_addr'range loop
            expect_ram(ram_addr(i), std_logic_vector(to_unsigned(16#11# * (i + 1) mod 256, 8)), "RAM after gap writes");
        end loop;
        -- 4000H-47FFH: the board RAM. The device answers there only with S0_SHADOW.
        if S0_SHADOW then
            if INIT_FILE'length > 0 then
                expect_ram(16#4000#, std_logic_vector(to_unsigned((7 * 16#4000# + 3) mod 256, 8)), "S0 preload");
                expect_ram(16#47FF#, std_logic_vector(to_unsigned((7 * 16#47FF# + 3) mod 256, 8)), "S0 preload");
            end if;
            put(16#4000#, x"3C"); put(16#47FF#, x"C3");
            expect_ram(16#4000#, x"3C", "S0 write");
            expect_ram(16#47FF#, x"C3", "S0 write");
            ad <= x"4000"; dme0 <= '0'; y0 <= '1'; rwn <= '1'; odn <= '0';
            for i in 1 to 4 loop wait until rising_edge(clk); end loop;
            wait for 1 ns;
            checks <= checks + 1;
            if oe_a /= '0' or oe_b /= '0' then fails <= fails + 1; report "FAIL S0 in ME1" severity error; end if;
            dme0 <= '1';
        else
            expect_none(16#4000#, '1', "S0 gap");
            expect_none(16#47FF#, '1', "S0 gap");
            put(16#4000#, x"EE");
        end if;
        -- ME1 cycle (DME0 low): nothing answers, and a write is ignored
        expect_none(16#0000#, '0', "ME1");
        expect_none(16#8000#, '0', "ME1");
        expect_none(16#5000#, '0', "ME1");
        ad <= x"0000"; dme0 <= '0'; y0 <= '0'; rwn <= '0'; di <= x"77";
        for i in 1 to 4 loop wait until rising_edge(clk); end loop;
        rwn <= '1'; dme0 <= '1';
        expect_ram(16#0000#, x"11", "ME1 write ignored");
        -- output disabled: ODn high
        ad <= x"0000"; odn <= '1'; rwn <= '1';
        for i in 1 to 4 loop wait until rising_edge(clk); end loop;
        wait for 1 ns;
        checks <= checks + 1;
        if oe_a /= '0' or oe_b /= '0' then fails <= fails + 1; report "FAIL ODn high" severity error; end if;
        wait for 1 ns;
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        done <= true;
        wait;
    end process;
end architecture;
