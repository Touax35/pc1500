-- SPDX-License-Identifier: GPL-3.0-or-later
-- Self-checking testbench of the CE-155 RTL (devices/ce155/rtl, library ce155) against
-- the simulation model (devices/ce155/sim/CE155.vhd, library work).
--
-- Both get the same writes and reads on a bidirectional bus D. On each read the
-- two buses must be equal, and they must have the value that the test expects.
-- The RTL has the clock clk; the model has none.
--
-- Not tested: two banks selected at the same time. The model gives 'X' there,
-- the RTL gives the OR of the two data bytes (see devices/ce155/README.md).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

library ce155;

entity tb_ce155_rtl is end entity;

architecture sim of tb_ce155_rtl is
    signal clk   : std_logic := '0';
    signal Y0    : std_logic := '1';
    signal DME0  : std_logic := '0';
    signal S     : std_logic_vector(3 downto 0) := "1111";
    signal ODn   : std_logic := '1';
    signal RWn   : std_logic := '1';
    signal AD    : std_logic_vector(15 downto 0) := (others => '0');

    -- The bus of the model and the bus of the RTL. The test drives both.
    signal Dm, Dr  : std_logic_vector(7 downto 0);
    signal wdata   : std_logic_vector(7 downto 0) := (others => '0');
    signal wdrive  : std_logic := '0';

    constant Z8 : std_logic_vector(7 downto 0) := (others => 'Z');
begin
    clk <= not clk after 5 ns;

    Dm <= wdata when wdrive = '1' else (others => 'Z');
    Dr <= wdata when wdrive = '1' else (others => 'Z');

    model : entity work.CE155
        port map (Y0 => Y0, DME0 => DME0, S => S, ODn => ODn, RWn => RWn,
                  AD => AD, D => Dm);

    rtl : entity ce155.CE155
        port map (clk => clk, Y0 => Y0, DME0 => DME0, S => S, ODn => ODn,
                  RWn => RWn, AD => AD, D => Dr);

    stim : process
        variable fails  : integer := 0;
        variable checks : integer := 0;

        procedure check(ok : boolean; name : string) is
        begin
            checks := checks + 1;
            if ok then
                report "PASS: " & name;
            else
                report "FAIL: " & name severity error;
                fails := fails + 1;
            end if;
        end procedure;

        -- Write one byte. The address stays valid until the end of the write
        -- (the model checks it, tAW).
        procedure write(sel : std_logic_vector(3 downto 0); y : std_logic;
                        dme : std_logic; addr : std_logic_vector(15 downto 0);
                        data : std_logic_vector(7 downto 0)) is
        begin
            S <= sel; Y0 <= y; DME0 <= dme; AD <= addr; ODn <= '1'; RWn <= '1';
            wdrive <= '0';
            wait for 40 ns;
            wdata <= data; wdrive <= '1'; RWn <= '0';
            wait for 60 ns;
            RWn <= '1';
            wait for 20 ns;
            wdrive <= '0';
            wait for 20 ns;
        end procedure;

        -- Read one byte. The model and the RTL must agree with each other and
        -- with the expected value (Z8 = nothing drives the bus).
        procedure read(sel : std_logic_vector(3 downto 0); y : std_logic;
                       dme : std_logic; addr : std_logic_vector(15 downto 0);
                       expected : std_logic_vector(7 downto 0); name : string) is
        begin
            S <= sel; Y0 <= y; DME0 <= dme; AD <= addr; ODn <= '0'; RWn <= '1';
            wdrive <= '0';
            wait for 40 ns;
            check(Dm = Dr, name & ": model and RTL equal (model " & to_string(Dm) &
                           ", RTL " & to_string(Dr) & ")");
            check(Dr = expected, name & ": value " & to_string(Dr));
            ODn <= '1';
            wait for 20 ns;
        end procedure;
    begin
        wait for 50 ns;

        -- Banks 0 to 2 are selected by S(0) to S(2) (active low).
        write("1110", '1', '0', x"0123", x"A5");
        write("1101", '1', '0', x"0123", x"3C");
        write("1011", '1', '0', x"0123", x"96");
        write("1110", '1', '0', x"07FF", x"11");
        write("1110", '1', '0', x"0000", x"22");
        read ("1110", '1', '0', x"0123", x"A5", "bank 0, 0123");
        read ("1101", '1', '0', x"0123", x"3C", "bank 1, 0123 (separate from bank 0)");
        read ("1011", '1', '0', x"0123", x"96", "bank 2, 0123");
        read ("1110", '1', '0', x"07FF", x"11", "bank 0, last word");
        read ("1110", '1', '0', x"0000", x"22", "bank 0, first word");

        -- Only the low 11 bits address the RAM: 0923 is the same word as 0123.
        read ("1110", '1', '0', x"0923", x"A5", "bank 0, address bit 11 is not used");

        -- Nothing selected: nobody drives the bus.
        read ("1111", '1', '0', x"0123", Z8, "no bank selected");

        -- Bank 3 is selected by the TC40H138: AD13:AD11 = 111, DME0 high, Y0 low (3800H-3FFFH).
        write("1111", '0', '1', x"3823", x"5A");
        write("1111", '0', '1', x"3FFF", x"C3");
        read ("1111", '0', '1', x"3823", x"5A", "bank 3, 3823");
        read ("1111", '0', '1', x"3FFF", x"C3", "bank 3, last word");
        read ("1111", '0', '1', x"3023", Z8, "3023 is not in bank 3");
        read ("1111", '0', '0', x"3823", Z8, "bank 3 needs DME0");
        read ("1111", '1', '1', x"3823", Z8, "bank 3 needs Y0");
        read ("1110", '1', '0', x"07FF", x"11", "bank 0 is separate from bank 3");

        wait for 20 ns;  -- let the last updates land
        if fails = 0 then
            report "ALL CHECKS PASSED (" & integer'image(checks) & " checks)";
        else
            report "CHECKS FAILED: " & integer'image(fails) & " of " & integer'image(checks) severity error;
        end if;
        std.env.finish;
    end process;
end architecture sim;
