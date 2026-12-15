-- SPDX-License-Identifier: GPL-3.0-or-later
-- Self-checking testbench of the synthesisable versions in ../rtl: gates,
-- decoders, HM6116, TC5514, SC882G, SC618128F and CE155. The uPD4990AC in
-- ../rtl has the same ports as the simulation model, so tb_upd4990ac.vhd runs
-- against it unchanged.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.SC618128F_pkg.all;

entity tb_rtl is end entity;

architecture sim of tb_rtl is
  signal clk : std_logic := '0';
  signal fails : natural := 0;

  -- gates and decoders
  signal na, nb, no : std_logic_vector(3 downto 0) := (others => '0');
  signal ia, io6 : std_logic_vector(5 downto 0) := (others => '0');
  signal s138 : std_logic_vector(2 downto 0) := "000";
  signal g1, ng2a, ng2b : std_logic := '0';
  signal y138 : std_logic_vector(7 downto 0);
  signal ng1, a1, b1, ng2, a2, b2 : std_logic := '1';
  signal y139a, y139b : std_logic_vector(3 downto 0);

  -- HM6116
  signal hA : std_logic_vector(10 downto 0) := (others => '0');
  signal hDI, hDO : std_logic_vector(7 downto 0) := (others => '0');
  signal hDOE : std_logic;
  signal hCSn, hOEn, hWEn : std_logic := '1';

  -- TC5514
  signal tA : std_logic_vector(9 downto 0) := (others => '0');
  signal tDI, tDO : std_logic_vector(3 downto 0) := (others => '0');
  signal tDOE : std_logic;
  signal tCSn, tRW : std_logic := '1';

  -- SC882G
  signal lS : std_logic_vector(40 downto 1);
  signal lDI, lDO : std_logic_vector(4 downto 1) := (others => '0');
  signal lDOE : std_logic;
  signal lRW, lCE : std_logic := '1';
  signal lDIS, lHA : std_logic := '0';
  -- expected S3, S6 and S40 for phases 0 to 7 (see the SC882G checks)
  constant s3_exp  : std_logic_vector(0 to 7) := "10100001";
  constant s6_exp  : std_logic_vector(0 to 7) := "11010000";
  constant s40_exp : std_logic_vector(0 to 7) := "00001111";
  signal lB : std_logic_vector(8 downto 1) := (others => '0');

  -- SC618128F
  signal rA : std_logic_vector(13 downto 0) := (others => '0');
  signal rD : std_logic_vector(7 downto 0);
  signal rDOE : std_logic;
  signal rOE0, rOE1 : std_logic := '1';

  -- CE155
  signal cY0, cDME0, cODn, cRWn : std_logic := '1';
  signal cS : std_logic_vector(3 downto 0) := "1111";
  signal cAD : std_logic_vector(15 downto 0) := (others => '0');
  signal cDI, cDO : std_logic_vector(7 downto 0) := (others => '0');
  signal cDOE : std_logic;
begin
  clk <= not clk after 5 ns;

  u000 : entity work.TC40H000F port map (a => na, b => nb, o => no);
  u001 : entity work.TC50H001F port map (i => ia, o => io6);
  u138 : entity work.TC40H138 port map (A => s138, G1 => g1, nG2A => ng2a, nG2B => ng2b, Y => y138);
  u139 : entity work.TC40H139 port map (nG1 => ng1, A1 => a1, B1 => b1, Y1 => y139a,
                                        nG2 => ng2, A2 => a2, B2 => b2, Y2 => y139b);
  uhm  : entity work.HM6116 port map (clk => clk, A => hA, DI => hDI, DO => hDO, DOE => hDOE,
                                      CSn => hCSn, OEn => hOEn, WEn => hWEn);
  utc  : entity work.TC5514 port map (clk => clk, A => tA, DI => tDI, DO => tDO, DOE => tDOE,
                                      CSn => tCSn, RW => tRW);
  ulcd : entity work.SC882G port map (clk => clk, S => lS, VA => '0', VB => '0', DIS => lDIS, HA => lHA,
                                      DI => lDI, DO => lDO, DOE => lDOE, RW => lRW, CE => lCE, B => lB);
  urom : entity work.SC618128F port map (clk => clk, nOE0 => rOE0, nOE1 => rOE1, A => rA, D => rD, DOE => rDOE);
  uce  : entity work.CE155 port map (clk => clk, Y0 => cY0, DME0 => cDME0, S => cS, ODn => cODn,
                                     RWn => cRWn, AD => cAD, DI => cDI, DO => cDO, DOE => cDOE);

  stim : process
    procedure chk(cond : boolean; msg : string) is
    begin
      if not cond then fails <= fails + 1; report "FAIL: " & msg severity note; end if;
    end procedure;
    variable exp : std_logic_vector(7 downto 0);
  begin
    ---------------------------------------------------------------- gates
    for i in 0 to 15 loop
      for j in 0 to 15 loop
        na <= std_logic_vector(to_unsigned(i, 4)); nb <= std_logic_vector(to_unsigned(j, 4));
        wait for 1 ns;
        chk(no = not (na and nb), "NAND " & to_string(na) & " " & to_string(nb));
      end loop;
    end loop;
    ia <= "101101"; wait for 1 ns; chk(io6 = ia, "buffer");

    ---------------------------------------------------------------- 138
    for en in 0 to 1 loop
      for sel in 0 to 7 loop
        g1 <= '1'; ng2a <= '0'; ng2b <= '0';
        if en = 0 then ng2b <= '1'; end if;
        s138 <= std_logic_vector(to_unsigned(sel, 3)); wait for 1 ns;
        exp := (others => '1');
        if en = 1 then exp(sel) := '0'; end if;
        chk(y138 = exp, "138 en=" & integer'image(en) & " sel=" & integer'image(sel));
      end loop;
    end loop;
    g1 <= '0'; wait for 1 ns; chk(y138 = x"FF", "138 G1 low");

    ---------------------------------------------------------------- 139
    for sel in 0 to 3 loop
      ng1 <= '0'; ng2 <= '0';
      a1 <= to_unsigned(sel, 2)(0); b1 <= to_unsigned(sel, 2)(1);
      a2 <= to_unsigned(3 - sel, 2)(0); b2 <= to_unsigned(3 - sel, 2)(1);
      wait for 1 ns;
      exp(3 downto 0) := "1111"; exp(sel) := '0';
      chk(y139a = exp(3 downto 0), "139 sec1 sel=" & integer'image(sel));
      exp(3 downto 0) := "1111"; exp(3 - sel) := '0';
      chk(y139b = exp(3 downto 0), "139 sec2 sel=" & integer'image(sel));
    end loop;
    ng1 <= '1'; ng2 <= '1'; wait for 1 ns;
    chk(y139a = "1111" and y139b = "1111", "139 inhibited");

    ---------------------------------------------------------------- HM6116
    hA <= "00000000101"; hDI <= x"A5"; hCSn <= '0'; hWEn <= '0'; wait until rising_edge(clk); wait for 1 ns;
    hWEn <= '1'; hOEn <= '0'; wait for 1 ns;
    chk(hDOE = '1' and hDO = x"A5", "HM6116 read back A5, got " & to_string(hDO));
    hOEn <= '1'; wait for 1 ns; chk(hDOE = '0', "HM6116 DOE low when OE high");
    hOEn <= '0'; hCSn <= '1'; wait for 1 ns; chk(hDOE = '0', "HM6116 DOE low when CS high");
    hCSn <= '0'; hA <= "00000000110"; hWEn <= '0'; hDI <= x"3C"; wait until rising_edge(clk); wait for 1 ns;
    hWEn <= '1'; hA <= "00000000101"; wait for 1 ns;
    chk(hDO = x"A5", "HM6116 neighbour unchanged, got " & to_string(hDO));
    hA <= "00000000110"; wait for 1 ns; chk(hDO = x"3C", "HM6116 second word");
    hCSn <= '1';

    ---------------------------------------------------------------- TC5514
    tA <= "0000000011"; tDI <= x"9"; tCSn <= '0'; tRW <= '0'; wait until rising_edge(clk); wait for 1 ns;
    tRW <= '1'; wait for 1 ns;
    chk(tDOE = '1' and tDO = x"9", "TC5514 read back 9, got " & to_string(tDO));
    tCSn <= '1'; wait for 1 ns; chk(tDOE = '0', "TC5514 DOE low when CS high");
    tCSn <= '0'; tA <= "0000000100"; wait for 1 ns; chk(tDO = x"0", "TC5514 other word is 0");
    tCSn <= '1';

    ---------------------------------------------------------------- SC882G
    lB <= x"05"; lDI <= x"B"; lCE <= '0'; lRW <= '0'; wait until rising_edge(clk); wait for 1 ns;
    lRW <= '1'; wait for 1 ns; chk(lDOE = '1' and lDO = x"B", "SC882G read back B, got " & to_string(lDO));
    -- B8..B1 = segment (B8 B7 B6 B4 B3 B2 B1) and half (B5): 57H is segment 39, half 1
    lB <= x"57"; lRW <= '0'; lDI <= x"F"; wait until rising_edge(clk); wait for 1 ns;  -- last word
    lRW <= '1'; wait for 1 ns; chk(lDO = x"F", "SC882G last word");
    lB <= x"58"; lRW <= '0'; lDI <= x"6"; wait until rising_edge(clk); wait for 1 ns;  -- segment 40: no such word
    lRW <= '1'; wait for 1 ns; chk(lDO = x"0", "SC882G out of range reads 0");
    lB <= x"05"; wait for 1 ns; chk(lDO = x"B", "SC882G word 5 unchanged");
    lCE <= '1'; wait for 1 ns; chk(lDOE = '0', "SC882G DOE low when CE high");
    -- Segment outputs: segment 2 = B 02H (half 0, phases 0-3) and 12H (half 1, phases 4-7)
    lCE <= '0'; lRW <= '0';
    lB <= x"02"; lDI <= "0101"; wait until rising_edge(clk); wait for 1 ns;
    lB <= x"12"; lDI <= "1000"; wait until rising_edge(clk); wait for 1 ns;
    lRW <= '1'; lCE <= '1';
    chk(lS = (40 downto 1 => '0'), "SC882G S all 0 while DIS = 0");
    lDIS <= '1'; wait for 1 ns;
    -- Expected per phase: S3 from segment 2 (0101, then 1000), S6 from segment 5
    -- (B at 05H: 1011, phases 0, 1, 3), S40 from segment 39 (F at 57H: phases 4-7).
    for p in 0 to 7 loop
      chk(lS(3) = s3_exp(p) and lS(6) = s6_exp(p) and lS(40) = s40_exp(p),
          "SC882G S3, S6, S40 in phase " & integer'image(p) & ": " & std_logic'image(lS(3)) & std_logic'image(lS(6)) & std_logic'image(lS(40)));
      lHA <= '1'; wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns;
      lHA <= '0'; wait until rising_edge(clk); wait for 1 ns;
    end loop;
    chk(lS(3) = '1', "SC882G phase wraps to 0 after 8 HA edges");
    lDIS <= '0'; wait for 1 ns;

    ---------------------------------------------------------------- ROM
    rOE0 <= '0'; rOE1 <= '0';
    for a in 0 to 3 loop
      rA <= std_logic_vector(to_unsigned(a, 14)); wait until rising_edge(clk); wait for 1 ns;
      chk(rD = rom_data(a) and rDOE = '1', "ROM byte " & integer'image(a) & " got " & to_string(rD));
    end loop;
    rA <= "11111111111111"; wait until rising_edge(clk); wait for 1 ns;
    chk(rD = rom_data(16383), "ROM last byte");
    rOE1 <= '1'; wait for 1 ns; chk(rDOE = '0', "ROM DOE low when nOE1 high");

    ---------------------------------------------------------------- CE155
    -- bank 0 through S(0): write at 0x0123, read it back
    cY0 <= '1'; cDME0 <= '0'; cS <= "1110"; cAD <= x"0123"; cDI <= x"5A"; cRWn <= '0'; cODn <= '1';
    wait until rising_edge(clk); wait for 1 ns;
    cRWn <= '1'; cODn <= '0'; wait for 1 ns;
    chk(cDOE = '1' and cDO = x"5A", "CE155 bank 0 read back, got " & to_string(cDO));
    cS <= "1111"; wait for 1 ns; chk(cDOE = '0', "CE155 nothing selected");
    cS <= "1101"; wait for 1 ns; chk(cDOE = '1' and cDO = x"00", "CE155 bank 1 is separate");
    -- Bank 3 would be selected by the TC40H138 (AD13:AD11 = 111, DME0 high,
    -- Y0 low), but CE155 ties nG2B to '1' (as the simulation model does), so
    -- the decoder is never enabled. Characterisation: no bank answers.
    cS <= "1111"; cY0 <= '0'; cDME0 <= '1'; cAD <= x"3800"; cRWn <= '1'; cODn <= '0';
    wait for 1 ns;
    chk(cDOE = '0', "CE155 decoder bank is never selected (nG2B tied high)");

    wait for 1 ns;  -- let the last fails update land
    if fails = 0 then
      report "ALL CHECKS PASSED";
    else
      report integer'image(fails) & " CHECK(S) FAILED" severity failure;
    end if;
    wait;
  end process;
end architecture;
