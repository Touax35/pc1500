-- SPDX-License-Identifier: GPL-3.0-or-later
-- Boot harness of the synthesisable board (../rtl/PC1500.vhd): reset, then BFI high
-- (the ON key), then run. It checks nothing by itself; tools read the buses
-- from a VCD. Needs the cpu5801 sources.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_pc1500 is end entity;

architecture sim of tb_pc1500 is
  signal clk, resetn, bfi : std_logic := '0';
  signal key_in, pa, pb : std_logic_vector(7 downto 0) := (others => 'H');
  signal pc : std_logic_vector(7 downto 0);
  signal cmt_out, buzzer, mod_y0, mod_y2, mod_od, mod_me1, mod_dme0, mod_dme1, mod_pu, mod_pv, mod_pos : std_logic;
begin
  clk <= not clk after 5 ns;
  dut : entity work.PC1500
    port map (
      RESETn => resetn, SYSCLK => clk, XTAL32K => '0',
      VA => '0', VB => '0', VM => '0', VDIS => '0', BFI => bfi, BRQ => '0', MI => '0',
      HINn => '0', IRQ => '0', W0 => '0', W1 => '0', CMT_IN => '1',
      KEY_IN => key_in, PA => pa, PB => pb, PC => pc,
      CMT_OUT => cmt_out, BUZZER => buzzer,
      MOD_Y0 => mod_y0, MOD_Y2 => mod_y2, MOD_OD => mod_od, MOD_ME1 => mod_me1,
      MOD_DME0 => mod_dme0, MOD_DME1 => mod_dme1, MOD_PU => mod_pu, MOD_PV => mod_pv,
      MOD_POS => mod_pos);
  process begin
    wait for 200 ns; bfi <= '1'; wait for 100 ns; bfi <= '0'; resetn <= '1';
    wait;
  end process;
end architecture;
