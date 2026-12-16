-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : LH5801 / rtl
-- File                : components/rtl/LH5801.vhd
-- Purpose             : Synthesisable model of the Sharp LH5801 CPU chip, with
--                       its real pin names. A thin wrapper: all the logic is in
--                       LH5801_core.vhd (the cpu5801 core plus the clock, WAIT,
--                       timer and LCD-timing logic).
-- Reference model     : components/sim/LH5801.vhd
-- Documentation       : LH5801_core.vhd header (pin functions, bus cycle)
--
-- Differences from the simulation model (port changes):
--   * clk is a new port: the system clock all logic runs on. pOS is derived
--     from it (CLK_PER_POS clk cycles per pOS period).
--   * The bidirectional data bus D is split: D_in (read data), D_out (write
--     data) and D_oe ('1' = the chip drives the bus).
--   * INN and XL are plain inputs. XL (the crystal) is not used, since pOS
--     comes from clk.
--   * VA, VB, VM and VDIS (LCD supplies) are not modelled.
--   * HINn is the LCD counter input: connect HA to it.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LH5801 is
    generic (
        CLK_PER_POS : positive := 8;
        HA_DIV      : positive := 2560
    );
    port (
        -- Clock and reset
        clk    : in  std_logic;                      -- system clock (not a chip pin)
        RESETn : in  std_logic;                      -- reset, active low
        XL     : in  std_logic_vector(1 downto 0);   -- crystal pins, unused

        -- System clock and wait
        pOS    : out std_logic;                      -- system clock output
        wWAIT  : in  std_logic;                      -- '1' = hold the bus cycle
        HA     : out std_logic;                      -- LCD timing output (HIN divider)

        -- Memory bus
        AD     : out std_logic_vector(15 downto 0);  -- address
        ME0    : out std_logic;                      -- memory enable 0
        ME1    : out std_logic;                      -- memory enable 1
        D_in   : in  std_logic_vector(7 downto 0);   -- read data
        D_out  : out std_logic_vector(7 downto 0);   -- write data
        D_oe   : out std_logic;                      -- '1' = drive D_out (write cycle)
        INN    : in  std_logic_vector(7 downto 0);   -- input port
        RWn    : out std_logic;                      -- '1' = read, '0' = write

        -- Interrupts
        NMI    : in  std_logic;                      -- non-maskable interrupt
        MI     : in  std_logic;                      -- maskable interrupt

        -- LCD
        HINn   : in  std_logic;                      -- LCD counter input (connect HA)
        H      : out std_logic_vector(7 downto 0);   -- LCD common phase outputs
        VA     : in  std_logic;                      -- LCD supply, unused
        VB     : in  std_logic;                      -- LCD supply, unused
        VM     : in  std_logic;                      -- LCD supply, unused
        VDIS   : in  std_logic;                      -- LCD supply, unused

        -- Outputs set by the program and display control
        PU     : out std_logic;                      -- program-controlled output PU
        PV     : out std_logic;                      -- program-controlled output PV
        DISP   : out std_logic;                      -- display enable, '1' sets H(i) active

        -- Control
        OPF    : out std_logic;                      -- status output, see LH5801_core
        BAK    : out std_logic;                      -- bus acknowledge
        BRQ    : in  std_logic;                      -- bus request
        OD     : out std_logic;                      -- memory output enable (read cycle)

        -- Other
        Pphi   : out std_logic;                      -- held at '0', see LH5801_core
        BFO    : out std_logic;                      -- BF flip-flop output (not BF)
        BFI    : in  std_logic                       -- BF flip-flop set input
    );
end entity LH5801;

architecture rtl of LH5801 is
begin
    -- Pure pass-through of the core; the port HINn is the core's HIN.
    core : entity work.LH5801_core
        generic map (CLK_PER_POS => CLK_PER_POS, HA_DIV => HA_DIV)
        port map (
            clk => clk, RESETn => RESETn, wWAIT => wWAIT, BRQ => BRQ, NMI => NMI, MI => MI,
            BFI => BFI, HIN => HINn, INN => INN, D_in => D_in,
            pOS => pOS, HA => HA, AD => AD, ME0 => ME0, ME1 => ME1, RWn => RWn,
            D_out => D_out, D_oe => D_oe, OD => OD, H => H, PU => PU, PV => PV,
            DISP => DISP, OPF => OPF, BAK => BAK, BFO => BFO, Pphi => Pphi);
end architecture rtl;
