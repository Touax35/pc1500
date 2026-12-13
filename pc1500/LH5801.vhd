-- SPDX-License-Identifier: GPL-3.0-or-later


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity LH5801 is
port (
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
begin
end architecture LH5801_arch;

