-- SPDX-License-Identifier: GPL-3.0-or-later
-- LH5801: CPU chip pins. Synthesisable version of ../LH5801.vhd: the T5801 core
-- with the LH5801 clock, WAIT, timer and LCD-timing logic (LH5801_core.vhd).
-- Port changes against the simulation stub: clk is new, the bidirectional D is
-- split into D_in, D_out and D_oe, and INN and XL are plain inputs. XL, VA, VB,
-- VM, VDIS and HINn: XL (the crystal) is not used, since pOS comes from clk; the
-- supplies are not modelled. HINn is the LCD counter input (connect HA to it).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LH5801 is
    generic (
        CLK_PER_POS : positive := 8;
        HA_DIV      : positive := 2560
    );
    port (
        clk    : in  std_logic;
        RESETn : in  std_logic;
        XL     : in  std_logic_vector(1 downto 0);

        pOS    : out std_logic;
        wWAIT  : in  std_logic;
        HA     : out std_logic;

        AD     : out std_logic_vector(15 downto 0);
        ME0    : out std_logic;
        ME1    : out std_logic;
        D_in   : in  std_logic_vector(7 downto 0);
        D_out  : out std_logic_vector(7 downto 0);
        D_oe   : out std_logic;
        INN    : in  std_logic_vector(7 downto 0);
        RWn    : out std_logic;

        NMI    : in  std_logic;
        MI     : in  std_logic;

        HINn   : in  std_logic;
        H      : out std_logic_vector(7 downto 0);
        VA     : in  std_logic;
        VB     : in  std_logic;
        VM     : in  std_logic;
        VDIS   : in  std_logic;

        PU     : out std_logic;
        PV     : out std_logic;
        DISP   : out std_logic;

        OPF    : out std_logic;
        BAK    : out std_logic;
        BRQ    : in  std_logic;
        OD     : out std_logic;

        Pphi   : out std_logic;
        BFO    : out std_logic;
        BFI    : in  std_logic
    );
end entity LH5801;

architecture rtl of LH5801 is
begin
    core : entity work.LH5801_core
        generic map (CLK_PER_POS => CLK_PER_POS, HA_DIV => HA_DIV)
        port map (
            clk => clk, RESETn => RESETn, wWAIT => wWAIT, BRQ => BRQ, NMI => NMI, MI => MI,
            BFI => BFI, HIN => HINn, INN => INN, D_in => D_in,
            pOS => pOS, HA => HA, AD => AD, ME0 => ME0, ME1 => ME1, RWn => RWn,
            D_out => D_out, D_oe => D_oe, OD => OD, H => H, PU => PU, PV => PV,
            DISP => DISP, OPF => OPF, BAK => BAK, BFO => BFO, Pphi => Pphi);
end architecture rtl;
