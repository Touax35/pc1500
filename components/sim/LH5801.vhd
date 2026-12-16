-- SPDX-License-Identifier: GPL-3.0-or-later
-- LH5801: CPU chip pins, simulation model. The cpu5801 core plus the LH5801 clock,
-- WAIT, BF, bus-control and LCD-timing logic, in ../rtl/LH5801_core.vhd (which
-- needs the cpu5801 sources). This entity adds the tri-state data bus and the
-- original port list, with one new port: clk, the model clock (the pOS period is
-- CLK_PER_POS clk cycles). XL, VA, VB, VM and VDIS are not used. The
-- bus is not released while BAK is high, since there is no other bus master.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LH5801 is
    generic (
        CLK_PER_POS : positive := 8;
        HA_DIV      : positive := 2560
    );
    port (
        clk    : in    std_logic;
        RESETn : in    std_logic;
        XL     : inout std_logic_vector(1 downto 0);

        -- clock control
        pOS    : out   std_logic;
        wWAIT  : in    std_logic;
        HA     : out   std_logic;

        -- memory interface
        AD     : out   std_logic_vector(15 downto 0);
        ME0    : out   std_logic;
        ME1    : out   std_logic;
        D      : inout std_logic_vector(7 downto 0);
        INN    : inout std_logic_vector(7 downto 0);
        RWn    : out   std_logic;

        -- interface
        NMI    : in    std_logic;
        MI     : in    std_logic;

        -- LCD driver interface
        HINn   : in    std_logic;
        H      : out   std_logic_vector(7 downto 0);
        VA     : in    std_logic;
        VB     : in    std_logic;
        VM     : in    std_logic;
        VDIS   : in    std_logic;

        -- Flip-flop outputs
        PU     : out   std_logic;
        PV     : out   std_logic;
        DISP   : out   std_logic;

        OPF    : out   std_logic;
        BAK    : out   std_logic;
        BRQ    : in    std_logic;
        OD     : out   std_logic;

        Pphi   : out   std_logic;
        BFO    : out   std_logic;
        BFI    : in    std_logic
    );
end entity LH5801;

architecture LH5801_arch of LH5801 is
    signal d_out : std_logic_vector(7 downto 0);
    signal d_oe  : std_logic;
begin
    core : entity work.LH5801_core
        generic map (CLK_PER_POS => CLK_PER_POS, HA_DIV => HA_DIV)
        port map (
            clk => clk, RESETn => RESETn, wWAIT => wWAIT, BRQ => BRQ, NMI => NMI, MI => MI,
            BFI => BFI, HIN => HINn, INN => INN, D_in => D,
            pOS => pOS, HA => HA, AD => AD, ME0 => ME0, ME1 => ME1, RWn => RWn,
            D_out => d_out, D_oe => d_oe, OD => OD, H => H, PU => PU, PV => PV,
            DISP => DISP, OPF => OPF, BAK => BAK, BFO => BFO, Pphi => Pphi);

    D  <= d_out when d_oe = '1' else (others => 'Z');
    XL <= (others => 'Z');
end architecture LH5801_arch;
