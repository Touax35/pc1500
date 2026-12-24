-- SPDX-License-Identifier: GPL-3.0-or-later
-- Testbench of CE150_plotter: motor steps, position, home sensor and pen color.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ce150_plotter is end entity;

architecture sim of tb_ce150_plotter is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal pc : std_logic_vector(7 downto 0) := x"00";
    signal home, xs, xd, ys, yd : std_logic;
    signal col : std_logic_vector(1 downto 0);
    signal xp, yp : signed(15 downto 0);
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 5 ns;
    dut : entity work.CE150_plotter
        port map (clk => clk, RESET => reset, PC => pc, HOME => home, COLOR => col, X_POS => xp, Y_POS => yp,
                  X_STEP => xs, X_DIR => xd, Y_STEP => ys, Y_DIR => yd);
    process
        type ring_t is array (0 to 3) of std_logic_vector(3 downto 0);
        constant R : ring_t := ("0011", "1001", "1100", "0110");
        variable pa, pb : natural := 0;
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
        procedure stepa(n : integer) is
        begin
            for i in 1 to abs n loop
                if n > 0 then pa := (pa + 1) mod 4; else pa := (pa + 3) mod 4; end if;
                pc(3 downto 0) <= R(pa); wait for 50 ns;
            end loop;
        end procedure;
        procedure stepb(n : integer) is
        begin
            for i in 1 to abs n loop
                if n > 0 then pb := (pb + 1) mod 4; else pb := (pb + 3) mod 4; end if;
                pc(7 downto 4) <= R(pb); wait for 50 ns;
            end loop;
        end procedure;
    begin
        wait for 30 ns; reset <= '0'; wait for 30 ns;
        chk("home after reset", home = '1' and xp = 0);
        pc(3 downto 0) <= R(0); wait for 50 ns;         -- first phase: no step
        chk("first phase is no step", xp = 0);
        stepa(30);
        chk("30 steps right: X = 30, sensor high", xp = 30 and home = '0');
        stepa(-30);
        chk("30 steps back: X = 0, sensor low (homing of A66FH)", xp = 0 and home = '1');
        stepa(-5);
        chk("stop at the left end", xp = 0);
        stepa(3); pc(3 downto 0) <= "0000"; wait for 50 ns; pc(3 downto 0) <= R(pa); wait for 50 ns;
        chk("off and on at the same phase: no step", xp = 3);
        pc(3 downto 0) <= R((pa + 2) mod 4); wait for 50 ns;
        chk("jump of two phases: no step", xp = 3);
        pa := (pa + 2) mod 4;
        pc(7 downto 4) <= R(0); wait for 50 ns;
        stepb(10); stepb(-4);
        chk("motor B counts its own steps", yp = 6 and xp = 3);
        -- revolver: the 30-step trip of the checks above was the first one (homing): not counted
        chk("color 0 after the homing trip", col = "00");
        stepa(-3);
        stepa(30); stepa(-30);
        chk("one wiggle: half step, color 0", col = "00");
        stepa(30); stepa(-30);
        chk("two wiggles: color 1", col = "01");
        stepa(45); stepa(-45);
        chk("a 45-step trip does not count", col = "01");
        stepa(10); stepa(-10);
        chk("a 10-step trip does not count", col = "01");
        for i in 1 to 4 loop stepa(30); stepa(-30); end loop;
        chk("four more wiggles: color 3", col = "11");
        stepa(30); stepa(-30); stepa(30); stepa(-30);
        chk("two more: wrap to color 0", col = "00");
        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
