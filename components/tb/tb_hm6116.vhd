-- SPDX-License-Identifier: GPL-3.0-or-later
-- Testbench of the HM6116 simulation model (components/sim/HM6116.vhd):
-- write, read, released bus, undefined address.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
entity tb_hm6116 is end entity;
architecture sim of tb_hm6116 is
  signal A : std_logic_vector(10 downto 0) := (others => '0');
  signal IO : std_logic_vector(7 downto 0) := (others => 'Z');
  signal CSn, OEn, WEn : std_logic := '1';
  signal fails : natural := 0;
begin
  dut : entity work.HM6116 port map (A => A, IO => IO, CSn => CSn, OEn => OEn, WEn => WEn);
  stim : process
    procedure chk(cond : boolean; msg : string) is
    begin
      if not cond then fails <= fails + 1; report "FAIL: " & msg severity note; end if;
    end procedure;
  begin
    -- 1. normal write to 0x005 then read back
    A <= "00000000101"; IO <= x"A5"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; IO <= (others => 'Z'); wait for 10 ns;
    CSn <= '0'; OEn <= '0'; WEn <= '1'; wait for 10 ns;
    chk(IO = x"A5", "read 0x005 should be A5, got " & to_string(IO));
    CSn <= '1'; OEn <= '1'; wait for 10 ns;
    chk(IO = "ZZZZZZZZ", "bus must be released when CS is high, got " & to_string(IO));
    -- 2. X address during write: expect error, no write
    A <= "0000000X101"; IO <= x"3C"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; wait for 10 ns;
    A <= "00000000101"; IO <= (others => 'Z'); wait for 10 ns;
    CSn <= '0'; OEn <= '0'; WEn <= '1'; wait for 10 ns;
    chk(IO = x"A5", "undefined-address write must not change 0x005, got " & to_string(IO));
    CSn <= '1'; OEn <= '1'; wait for 10 ns;
    -- 3. address change during active write: expect tAW error
    A <= "00000000001"; IO <= x"11"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    A <= "00000000010"; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; wait for 10 ns;
    -- the model warns here; where the data lands is not specified, so it is not checked
    wait for 1 ns;  -- let the last fails update land
    if fails = 0 then
      report "ALL CHECKS PASSED";
    else
      report integer'image(fails) & " CHECK(S) FAILED" severity failure;
    end if;
    wait;
  end process;
end architecture;
