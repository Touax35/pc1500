library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
entity tb_hm6116 is end entity;
architecture sim of tb_hm6116 is
  signal A : std_logic_vector(10 downto 0) := (others => '0');
  signal IO : std_logic_vector(7 downto 0) := (others => 'Z');
  signal CSn, OEn, WEn : std_logic := '1';
begin
  dut : entity work.HM6116 port map (A => A, IO => IO, CSn => CSn, OEn => OEn, WEn => WEn);
  stim : process
  begin
    -- 1. normal write to 0x005 then read back
    A <= "00000000101"; IO <= x"A5"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; IO <= (others => 'Z'); wait for 10 ns;
    CSn <= '0'; OEn <= '0'; WEn <= '1'; wait for 10 ns;
    report "read 0x005 = " & integer'image(to_integer(unsigned(IO))) & " (expect 165)";
    CSn <= '1'; OEn <= '1'; wait for 10 ns;
    -- 2. X address during write: expect error, no write
    A <= "0000000X101"; IO <= x"3C"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; wait for 10 ns;
    A <= "00000000101"; IO <= (others => 'Z'); wait for 10 ns;
    CSn <= '0'; OEn <= '0'; WEn <= '1'; wait for 10 ns;
    report "after X-write, 0x005 = " & integer'image(to_integer(unsigned(IO))) & " (expect 165 still)";
    CSn <= '1'; OEn <= '1'; wait for 10 ns;
    -- 3. address change during active write: expect tAW error
    A <= "00000000001"; IO <= x"11"; wait for 10 ns;
    CSn <= '0'; WEn <= '0'; wait for 10 ns;
    A <= "00000000010"; wait for 10 ns;
    WEn <= '1'; CSn <= '1'; wait for 10 ns;
    wait;
  end process;
end architecture;
