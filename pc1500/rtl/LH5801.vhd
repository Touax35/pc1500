-- SPDX-License-Identifier: GPL-3.0-or-later
-- LH5801: CPU pin shell. Synthesisable version of ../LH5801.vhd.
--
-- PLACEHOLDER. Like the simulation stub it has no CPU in it: every output is
-- held at its inactive level, so the board built around it does nothing. It
-- exists so that rtl/PC1500.vhd synthesises. Replace the architecture with a
-- wrapper around the T5801 core (T5801/src/T5801.vhd): that needs a clock
-- scheme for pOS, HA and the display flip-flops, which is not done here.
--
-- Port changes against the simulation stub: the bidirectional D is split into
-- D_in, D_out and D_oe, and INN and XL are plain inputs.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LH5801 is
    port (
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
    pOS   <= '0';
    HA    <= '0';
    AD    <= (others => '0');
    ME0   <= '0';
    ME1   <= '0';
    D_out <= (others => '0');
    D_oe  <= '0';
    RWn   <= '1';
    H     <= (others => '0');
    PU    <= '0';
    PV    <= '0';
    DISP  <= '0';
    OPF   <= '1';
    BAK   <= '0';
    OD    <= '1';
    Pphi  <= '0';
    BFO   <= '1';
end architecture rtl;
