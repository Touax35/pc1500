-- SPDX-License-Identifier: GPL-3.0-or-later
-- Bus logger for the simulation board devices/pc1500/sim/PC1500.vhd: one line per CPU memory access.
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all; use std.textio.all;
entity tb_coh is generic (MAXACC : natural := 103000); end entity;
architecture sim of tb_coh is
  signal clk, resetn, bfi : std_logic := '0';
  signal key_in, pa, pb : std_logic_vector(7 downto 0) := (others => 'H');
  signal pc : std_logic_vector(7 downto 0);
  signal cen, wa, me0, me1, rwn : std_logic;
  signal ad : std_logic_vector(15 downto 0);
  signal db : std_logic_vector(7 downto 0);
  signal x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10 : std_logic;
  function bits(v : std_logic_vector) return string is
    variable r : string(1 to v'length); variable k : natural := 1;
  begin
    for i in v'range loop r(k) := std_logic'image(v(i))(2); k := k + 1; end loop;
    return r;
  end function;
  function hx(v : std_logic_vector) return string is
    constant H : string(1 to 16) := "0123456789ABCDEF";
    variable r : string(1 to v'length/4);
    variable nib, k : natural; variable bad : boolean := false;
    variable t : std_logic_vector(v'length-1 downto 0);
  begin
    t := v;
    for i in 0 to v'length/4-1 loop
      nib := 0;
      for j in 3 downto 0 loop
        k := i*4+j;
        nib := nib*2;
        case t(k) is when '1' | 'H' => nib := nib + 1; when '0' | 'L' => null; when others => bad := true; end case;
      end loop;
      r(v'length/4 - i) := H(nib+1);
    end loop;
    if bad then
      declare_bits: for i in 0 to 0 loop end loop declare_bits;
      return "<" & bits(v) & ">";
    end if;
    return r;
  end function;
begin
  clk <= not clk after 5 ns;
  pb <= "0HHHHHHH";   -- PB7 = ON key through the Schmitt circuit (released = 0); others weak high
  key_in <= (others => 'H');
  dut : entity work.PC1500
    port map (RESETn => resetn, MODEL_CLK => clk, XTAL32K => '0',
      VA => '0', VB => '0', VM => '0', VDIS => '0', BFI => bfi, BRQ => '0', MI => '0',
      HINn => '0', IRQ => '0', W0 => '0', W1 => '0', CMT_IN => '1',
      KEY_IN => key_in, PA => pa, PB => pb, PC => pc,
      CMT_OUT => x0, BUZZER => x1, MOD_Y0 => x2, MOD_Y2 => x3, MOD_OD => x4, MOD_ME1 => x5,
      MOD_DME0 => x6, MOD_DME1 => x7, MOD_PU => x8, MOD_PV => x9, MOD_POS => x10,
      DBG_CEN => cen, DBG_WA => wa, DBG_ME0 => me0, DBG_ME1 => me1, DBG_RWN => rwn, DBG_AD => ad, DBG_D => db);
  process begin
    wait for 200 ns; bfi <= '1'; wait for 100 ns; bfi <= '0'; resetn <= '1'; wait;
  end process;
  lb : block
  begin
  logger : process
    file f : text open write_mode is "vhdl.log";
    variable l : line; variable n : natural := 0; variable wseen : boolean := false; variable wd : std_logic_vector(7 downto 0);
  begin
    wait until rising_edge(clk);
    if rwn = '0' then wseen := true; wd := db; end if;
    if cen = '1' and wa = '0' and (me0 = '1' or me1 = '1') then
      if not wseen then write(l, string'("R ")); else write(l, string'("W ")); end if;
      if me1 = '1' then write(l, string'("1 ")); else write(l, string'("0 ")); end if;
      if wseen then write(l, hx(ad) & " " & hx(wd)); else write(l, hx(ad) & " " & hx(db)); end if; writeline(f, l);
      n := n + 1;
    end if;
    if cen = '1' then wseen := false;
      if n = MAXACC then report "max accesses at " & time'image(now); std.env.finish; end if;
    end if;
  end process;
  end block;
end architecture;
