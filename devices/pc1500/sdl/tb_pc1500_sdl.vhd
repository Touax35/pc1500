-- SPDX-License-Identifier: GPL-3.0-or-later
-- Runs the simulation board devices/pc1500/sim/PC1500.vhd in an SDL3 window: the LCD
-- (sdl architecture of LF8082GE) above the keyboard (KEYBOARD_sdl.vhd).
-- Reset, then BFI high (power on), then the ROM runs its cold start. The
-- keyboard drives the IN port from the PA strobes, PB7 (ON) and the
-- ALL RESET pulse. It checks nothing. tools/pc1500_sdl.sh builds and runs it.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_pc1500_sdl is end entity;

architecture sim of tb_pc1500_sdl is
  signal clk, resetn, bfi : std_logic := '0';
  signal xtal32k : std_logic := '0';
  signal board_resetn, on_key, all_reset : std_logic;
  signal key_in, pa, pb : std_logic_vector(7 downto 0) := (others => 'H');
  signal pc : std_logic_vector(7 downto 0);
  signal cmt_out, buzzer, mod_y0, mod_y2, mod_od, mod_me1, mod_dme0, mod_dme1, mod_pu, mod_pv, mod_pos : std_logic;
begin
  clk <= not clk after 5 ns;
  -- 32.768 kHz crystal of the uPD4990AC. Its TP output (64 Hz, on LH5810 PB5) times the
  -- ROM delays of 1/64 s; with no crystal they never end (the CE-158 TERMINAL waits on one).
  xtal32k <= not xtal32k after 15259 ns;
  pb <= on_key & "HHHHHHH";   -- PB7 = ON key through the Schmitt circuit (released = 0); others weak high
  key_in <= (others => 'H');  -- IN pull-ups; the keyboard pulls a line low
  board_resetn <= resetn and not all_reset;
  kbd : entity work.KEYBOARD
    port map (PA => pa, KEY_IN => key_in, ON_KEY => on_key, ALL_RESET => all_reset);
  dut : entity work.PC1500
    port map (
      RESETn => board_resetn, MODEL_CLK => clk, XTAL32K => xtal32k,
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
