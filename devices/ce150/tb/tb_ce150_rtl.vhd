-- SPDX-License-Identifier: GPL-3.0-or-later
-- Bus tests of CE150 (phase 1): ROM, PV, the LH5811 at B008-B00F, ME0 versus ME1.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ce150_rtl is end entity;

architecture sim of tb_ce150_rtl is
    signal clk, pos, reset : std_logic := '0';
    signal ad  : std_logic_vector(15 downto 0) := (others => '0');
    signal di, dout : std_logic_vector(7 downto 0) := (others => '0');
    signal doe, me1, rw, dme0, pv, int_o : std_logic;
    signal pa, pb, pc : std_logic_vector(7 downto 0);
    signal key : std_logic := '0';
    signal prt : std_logic := '1';
    signal fails, checks : natural := 0;
begin
    clk <= not clk after 5 ns;
    pos <= not pos after 385 ns;   -- about 1.3 MHz
    dut : entity work.CE150
        port map (clk => clk, RESET => reset, PHI_OS => pos, AD => ad, DI => di, DO => dout, DOE => doe,
                  ME1 => me1, RW => rw, DME0 => dme0, PV => pv, INT_I => '0', INT_O => int_o, FEED_KEY => key, PRINT_SW => prt,
                  PA_PIN => pa, PB_PIN => pb, PC_PIN => pc, PEN => open, COLOR => open, HOME => open, X_POS => open, Y_POS => open, X_STEP => open, X_DIR => open, Y_STEP => open, Y_DIR => open);

    process
        procedure cyc(a : std_logic_vector(15 downto 0); m1, w : std_logic; v : std_logic;
                      d : std_logic_vector(7 downto 0)) is
        begin
            ad <= a; me1 <= m1; rw <= not w; pv <= v; di <= d; dme0 <= '1';
            wait for 2 us;
        end procedure;
        procedure chk(name : string; ok : boolean) is
        begin
            checks <= checks + 1;
            if ok then report "PASS: " & name;
            else report "FAIL: " & name severity error; fails <= fails + 1; end if;
            wait for 1 ns;
        end procedure;
    begin
        reset <= '1'; me1 <= '0'; rw <= '1'; pv <= '0'; dme0 <= '1';
        wait for 3 us; reset <= '0'; wait for 3 us;

        cyc(x"A000", '0', '0', '0', x"00");
        chk("A000 reads C0, DOE", doe = '1' and dout = x"C0");
        cyc(x"A800", '0', '0', '0', x"00");
        chk("A800 reads BE (version 1)", doe = '1' and dout = x"BE");
        cyc(x"BFFF", '0', '0', '0', x"00");
        chk("BFFF is in the ROM", doe = '1');
        cyc(x"A000", '0', '0', '1', x"00");
        chk("PV high hides the ROM", doe = '0');
        cyc(x"8000", '0', '0', '0', x"00");
        chk("8000 is not the CE-150", doe = '0');
        cyc(x"C000", '0', '0', '0', x"00");
        chk("C000 is not the CE-150", doe = '0');

        -- LH5811: write DDA (B00C), read it back in ME1
        cyc(x"B00C", '1', '1', '0', x"5A");
        cyc(x"B00C", '1', '0', '0', x"00");
        chk("B00C DDA reads back 5A in ME1", doe = '1' and dout = x"5A");
        cyc(x"B00D", '1', '1', '0', x"A5");
        cyc(x"B00D", '1', '0', '0', x"00");
        chk("B00D DDB reads back A5", doe = '1' and dout = x"A5");
        cyc(x"B00C", '0', '0', '0', x"00");
        chk("B00C read in ME0 gives ROM, not the LH5811", doe = '1' and dout /= x"5A");
        cyc(x"9008", '1', '0', '0', x"00");
        chk("9008 in ME1 does not select the LH5811", doe = '0');
        cyc(x"0000", '0', '0', '0', x"00");

        -- PB7 is the paper feed key (pressed = 1, rising edge sets IF1), PA5 the PRINT switch
        cyc(x"B00D", '1', '1', '0', x"00");
        cyc(x"B00C", '1', '1', '0', x"00");
        cyc(x"B00A", '1', '1', '0', x"02");
        chk("PB7 is low with the key released", pb(7) = '0');
        chk("no interrupt before the key", int_o = '0');
        chk("PA5 is high in the P position", pa(5) = '1');
        prt <= '0'; wait for 1 us;
        chk("PA5 is low in the dot position", pa(5) = '0');
        prt <= '1';
        key <= '1'; wait for 5 us;
        chk("PB7 is high with the key pressed", pb(7) = '1');
        chk("key press raises INT", int_o = '1');
        cyc(x"B00B", '1', '0', '0', x"00");
        chk("IF1 is set", doe = '1' and dout(1) = '1');
        cyc(x"B00B", '1', '1', '0', x"00");
        chk("clearing IF1 drops INT (key still held)", int_o = '0');
        key <= '0'; wait for 5 us;
        chk("key release raises no INT", int_o = '0');

        if fails = 0 then report "ALL CHECKS PASSED (" & integer'image(checks) & ")";
        else report "CHECKS FAILED: " & integer'image(fails) severity error; end if;
        std.env.finish;
    end process;
end architecture;
