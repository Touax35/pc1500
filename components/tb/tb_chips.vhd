-- SPDX-License-Identifier: GPL-3.0-or-later
-- Testbench of the simulation models TC40H000F, TC50H001F, TC40H138,
-- TC40H139 and TC5514 (components/sim/).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
entity tb_chips is end entity;
architecture sim of tb_chips is
  signal na, nb : std_logic_vector(3 downto 0) := (others => '0');
  signal no : std_logic_vector(3 downto 0);
  signal ia : std_logic_vector(5 downto 0) := (others => '0');
  signal io6 : std_logic_vector(5 downto 0);
  signal s138a : std_logic_vector(2 downto 0) := "000";
  signal g1, ng2a, ng2b : std_logic := '0';
  signal y138 : std_logic_vector(7 downto 0);
  signal ng1, a1, b1, ng2, a2, b2 : std_logic := '1';
  signal y139a, y139b : std_logic_vector(3 downto 0);
  signal A, IO5 : std_logic_vector(9 downto 0);
  signal io : std_logic_vector(3 downto 0) := (others => 'Z');
  signal cs5, rw5 : std_logic := '1';
  signal fails : natural := 0;
begin
  u000 : entity work.TC40H000F port map (a => na, b => nb, o => no);
  u001 : entity work.TC50H001F port map (i => ia, o => io6);
  u138 : entity work.TC40H138 port map (A => s138a, G1 => g1, nG2A => ng2a, nG2B => ng2b, Y => y138);
  u139 : entity work.TC40H139 port map (nG1 => ng1, A1 => a1, B1 => b1, Y1 => y139a,
                                        nG2 => ng2, A2 => a2, B2 => b2, Y2 => y139b);
  u5514 : entity work.TC5514 port map (A => A, IO => io, CSn => cs5, RW => rw5);
  stim : process
    procedure chk(cond : boolean; msg : string) is
    begin
      if not cond then fails <= fails + 1; report "FAIL: " & msg severity note; end if;
    end procedure;
  begin
    -- TC40H000F NAND: a=1010, b=1100 -> and=1000 -> nand=0111
    na <= "1010"; nb <= "1100"; wait for 1 ns;
    chk(no = "0111", "NAND 1010/1100 should be 0111, got " & to_string(no));
    -- TC50H001F buffer
    ia <= "101101"; wait for 1 ns;
    chk(io6 = "101101", "buffer should copy input");
    ia <= "010010"; wait for 1 ns;
    chk(io6 = "010010", "buffer should follow input change");
    -- TC40H138: enabled, A=5 (101) -> Y5 low only
    g1 <= '1'; s138a <= "101"; wait for 1 ns;
    chk(y138 = "11011111", "138 select 5 wrong: " & to_string(y138));
    -- inhibited by G2A high
    ng2a <= '1'; wait for 1 ns;
    chk(y138 = "11111111", "138 should be all high when G2A high");
    ng2a <= '0';
    g1 <= '0'; wait for 1 ns;
    chk(y138 = "11111111", "138 should be all high when G1 low");
    g1 <= '1';
    -- undefined select: outputs X
    s138a <= "00X"; wait for 1 ns;
    chk(y138 = "XXXXXXXX", "138 undefined select should give X");
    s138a <= "010"; wait for 1 ns;
    -- TC40H139 section 1: nG=0, B=1,A=0 -> index 2 -> Y1 = 1011
    ng1 <= '0'; a1 <= '0'; b1 <= '1'; wait for 1 ns;
    chk(y139a = "1011", "139 sec1 B=1 A=0 should select Y2: " & to_string(y139a));
    -- section 2 independent: nG2=0, A2=1,B2=1 -> Y3 low -> 0111
    ng2 <= '0'; a2 <= '1'; b2 <= '1'; wait for 1 ns;
    chk(y139b = "0111", "139 sec2 A=1 B=1 should select Y3");
    chk(y139a = "1011", "139 sec1 unchanged by sec2");
    -- section 1 inhibited
    ng1 <= '1'; wait for 1 ns;
    chk(y139a = "1111", "139 sec1 inhibited should be all high");
    -- TC5514: write 0x9 to address 3, then read
    A <= "0000000011"; io <= "1001"; cs5 <= '0'; rw5 <= '0'; wait for 5 ns;
    rw5 <= '1'; cs5 <= '1'; io <= "ZZZZ"; wait for 5 ns;
    cs5 <= '0'; wait for 5 ns;
    chk(io = "1001", "5514 read-back should be 1001, got " & to_string(io));
    cs5 <= '1'; wait for 5 ns;
    chk(io = "ZZZZ", "5514 should release bus when CE high");
    -- TC5514 undefined address write: no write
    A <= "000000000X"; io <= "0110"; cs5 <= '0'; rw5 <= '0'; wait for 5 ns;
    rw5 <= '1'; cs5 <= '1'; io <= "ZZZZ"; wait for 5 ns;
    A <= "0000000011"; cs5 <= '0'; wait for 5 ns;
    chk(io = "1001", "5514 undefined-address write must not change addr 3");
    cs5 <= '1'; wait for 5 ns;
    wait for 1 ns;  -- let the last fails update land
    if fails = 0 then
      report "ALL CHECKS PASSED";
    else
      report integer'image(fails) & " CHECK(S) FAILED" severity failure;
    end if;
    wait;
  end process;
end architecture;
