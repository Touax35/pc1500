-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : uPD4990AC / rtl
-- File                : components/rtl/uPD4990AC.vhd
-- Purpose             : Synthesisable model of the NEC uPD4990AC serial calendar
--                       clock, with its real pins.
-- Reference model     : components/sim/uPD4990AC.vhd (same ports)
-- Documentation       : components/doc/uPD4990AC.md
--
-- This level only adds the open-drain buffers. All the logic is in
-- uPD4990AC_core.vhd, which has no tri-state. DOUT and TP drive '0' or release
-- the pin ('Z'); the pull-up is outside the chip. Use this entity at a
-- top-level pin; inside an FPGA use uPD4990AC_core.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity uPD4990AC is
    port (
        sysclk : in  std_logic;                       -- model clock (not a chip pin)
        C      : in  std_logic_vector(2 downto 0);    -- command pins C0-C2
        STB    : in  std_logic;                       -- strobe
        CS     : in  std_logic;                       -- chip select
        DIN    : in  std_logic;                       -- serial data input
        CLK    : in  std_logic;                       -- serial shift clock
        DOUT   : out std_logic;                       -- serial data output, open drain
        TP     : out std_logic;                       -- timing pulse output, open drain
        OE     : in  std_logic;                       -- DOUT output enable
        XTAL   : in  std_logic                        -- 32.768 kHz crystal
    );
end entity uPD4990AC;

architecture rtl of uPD4990AC is
    signal dout_oe, tp_oe : std_logic;   -- '1' = core pulls the pin low
begin
    core : entity work.uPD4990AC_core
        port map (sysclk => sysclk, C => C, STB => STB, CS => CS, DIN => DIN,
                  CLK => CLK, DOUT_OE => dout_oe, TP_OE => tp_oe, OE => OE,
                  XTAL => XTAL);

    -- Open-drain buffers
    DOUT <= '0' when dout_oe = '1' else 'Z';
    TP   <= '0' when tp_oe   = '1' else 'Z';

end architecture rtl;
