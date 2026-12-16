-- SPDX-License-Identifier: GPL-3.0-or-later
-- Runs the simulation board devices/pc1500/sim/PC1500.vhd in the SDL3 window, as
-- tb_pc1500_sdl.vhd, with a CE-158 on the 60-pin connector. The CE-158 is
-- the RTL (devices/ce158/rtl/CE158.vhd, library ce158). Its RS-232 port goes to a
-- pseudo-terminal of the host (devices/ce158/host/RS232_PTY.vhd and
-- devices/pc1500/sdl/ce158_pty.c); the run prints its name. It checks nothing.
-- CE158=1 tools/pc1500_sdl.sh builds and runs it.
--
-- Connector nets (devices/pc1500/doc/PC1500_connections.md, devices/ce158/doc/CE158_connections.md):
--   pOS, AD0-AD15, D0-D7, R/W, ME1, DME0 (PC-1500 LH5810), PU, PV, INT(IRQ).
--   The CE-158 INT output pulls the INT line up; on the PC-1500 that line is
--   the CPU MI input, so it drives the board's MI port.
-- The CE-158 power-on reset is the start-up reset of this run. ALL RESET of
-- the PC-1500 does not reset the CE-158 (it has its own power-on reset).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

library ce158;

entity tb_pc1500_ce158_sdl is end entity;

architecture sim of tb_pc1500_ce158_sdl is
  signal clk, resetn, bfi : std_logic := '0';
  signal xtal32k : std_logic := '0';
  signal board_resetn, on_key, all_reset : std_logic;
  signal key_in, pa, pb : std_logic_vector(7 downto 0) := (others => 'H');
  signal pc : std_logic_vector(7 downto 0);
  signal cmt_out, buzzer, mod_y0, mod_y2, mod_od, mod_me1, mod_dme0, mod_dme1, mod_pu, mod_pv, mod_pos : std_logic;
  -- connector
  signal mod_ad : std_logic_vector(15 downto 0);
  signal mod_d  : std_logic_vector(7 downto 0);
  signal mod_rw : std_logic;
  signal ce_di, ce_do : std_logic_vector(7 downto 0);
  signal ce_doe, ce_int, ce_reset : std_logic;
  -- RS-232, logic side
  signal txd, rxd, rts, dtr, cts, dsr, dcd : std_logic;
  signal uartclk : std_logic;
  signal uart_cr : std_logic_vector(7 downto 0);

  function hi (x : std_logic) return std_logic is
  begin
    if x = '0' or x = 'L' then return '0'; else return '1'; end if;
  end function;
begin
  clk <= not clk after 5 ns;  -- 100 MHz: MODEL_CLK of the board and clk of the CE-158 RTL
  -- 32.768 kHz crystal of the uPD4990AC. Its TP output (64 Hz, on LH5810 PB5) times the
  -- ROM delays of 1/64 s; with no crystal they never end (the CE-158 TERMINAL waits on one).
  xtal32k <= not xtal32k after 15259 ns;
  pb <= on_key & "HHHHHHH";   -- PB7 = ON key through the Schmitt circuit (released = 0); others weak high
  key_in <= (others => 'H');  -- IN pull-ups; the keyboard pulls a line low
  board_resetn <= resetn and not all_reset;
  ce_reset <= not resetn;

  kbd : entity work.KEYBOARD
    port map (PA => pa, KEY_IN => key_in, ON_KEY => on_key, ALL_RESET => all_reset);
  dut : entity work.PC1500
    port map (
      RESETn => board_resetn, MODEL_CLK => clk, XTAL32K => xtal32k,
      VA => '0', VB => '0', VM => '0', VDIS => '0', BFI => bfi, BRQ => '0', MI => ce_int,
      HINn => '0', IRQ => '0', W0 => '0', W1 => '0', CMT_IN => '1',
      KEY_IN => key_in, PA => pa, PB => pb, PC => pc,
      CMT_OUT => cmt_out, BUZZER => buzzer,
      MOD_Y0 => mod_y0, MOD_Y2 => mod_y2, MOD_OD => mod_od, MOD_ME1 => mod_me1,
      MOD_DME0 => mod_dme0, MOD_DME1 => mod_dme1, MOD_PU => mod_pu, MOD_PV => mod_pv,
      MOD_POS => mod_pos, MOD_AD => mod_ad, MOD_D => mod_d, MOD_RW => mod_rw);

  -- The CE-158 on the data bus
  mod_d <= ce_do when ce_doe = '1' else (others => 'Z');
  gen_di : for i in 0 to 7 generate
    ce_di(i) <= hi(mod_d(i));
  end generate;

  ce : entity ce158.CE158
    port map (
      clk => clk, RESET => ce_reset,
      PHI_OS => mod_pos, AD => mod_ad, DI => ce_di, DO => ce_do, DOE => ce_doe,
      ME1 => mod_me1, RW => mod_rw, DME0 => mod_dme0, PV => mod_pv, PU => mod_pu,
      INT_I => ce_int, INT_O => ce_int,
      TXD => txd, RXD => rxd, RTS_O => rts, CTS_I => cts, DSR_I => dsr, DCD_I => dcd, DTR_O => dtr,
      DATA => open, STROBE_n => open, BUSY => '1', INIT_n => open,
      MON_UARTCLK => uartclk, MON_UART_CR => uart_cr);

  host : entity work.RS232_PTY
    port map (TXD => txd, RXD => rxd, DTR => dtr, RTS => rts, CTS => cts, DSR => dsr, DCD => dcd,
              UARTCLK => uartclk, CR => uart_cr);

  process begin
    wait for 200 ns; bfi <= '1'; wait for 100 ns; bfi <= '0'; resetn <= '1';
    wait;
  end process;
end architecture;
