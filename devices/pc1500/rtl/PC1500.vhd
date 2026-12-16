-- SPDX-License-Identifier: GPL-3.0-or-later
-- PC1500: main board with its real pins. Synthesisable version of devices/pc1500/sim/PC1500.vhd.
--
-- This level has only tri-state buffers and pull-ups. All the logic is in
-- PC1500_core.vhd, which has no tri-state. Here PA and PB are bidirectional
-- pins again, and PB5 and PB6 get the pull-ups of the uPD4990AC open-drain
-- outputs. Use this entity at the top level of a design with real pins;
-- inside an FPGA use PC1500_core.
library ieee;
use ieee.std_logic_1164.all;

entity PC1500 is
    port (
        RESETn    : in    std_logic;                      -- external reset, active low
        SYSCLK    : in    std_logic;                      -- clock of RAM, ROM and uPD4990AC
        XTAL32K   : in    std_logic;                      -- 32.768 kHz for uPD4990AC

        VA, VB    : in    std_logic;                      -- LCD bias (from PSU)
        VM, VDIS  : in    std_logic;                      -- LCD bias / display disable
        BFI       : in    std_logic;                      -- BREAK key
        BRQ       : in    std_logic;                      -- bus request
        MI        : in    std_logic;
        HINn      : in    std_logic;
        IRQ       : in    std_logic;                      -- LH5810 IRQ
        W0, W1    : in    std_logic;                      -- LH5810 W0/W1
        CMT_IN    : in    std_logic;                      -- cassette in (LH5810 SD1)

        KEY_IN    : inout std_logic_vector(7 downto 0);   -- key matrix returns (CPU INN), input only
        PA        : inout std_logic_vector(7 downto 0);   -- LH5810 PA (key strobes)
        PB        : inout std_logic_vector(7 downto 0);   -- LH5810 PB
        PC        : out   std_logic_vector(7 downto 0);   -- LH5810 PC

        CMT_OUT   : out   std_logic;                      -- cassette out (LH5810 SD0)
        BUZZER    : out   std_logic;

        MOD_Y0    : out   std_logic;                      -- module connector
        MOD_Y2    : out   std_logic;
        MOD_OD    : out   std_logic;
        MOD_ME1   : out   std_logic;
        MOD_DME0  : out   std_logic;
        MOD_DME1  : out   std_logic;
        MOD_PU    : out   std_logic;
        MOD_PV    : out   std_logic;
        MOD_POS   : out   std_logic;
        MOD_AD    : out   std_logic_vector(15 downto 0);  -- address bus AD0-AD15
        MOD_RW    : out   std_logic;                      -- R/W ('1' = read)
        MOD_DO    : out   std_logic_vector(7 downto 0);   -- data bus, as the board sees it
        MOD_DI    : in    std_logic_vector(7 downto 0) := (others => '0');  -- data from a module
        MOD_DIE   : in    std_logic := '0'                -- '1' = the module drives the data bus
    );
end entity PC1500;

architecture PC1500_arch of PC1500 is
    signal pa_o, pa_oe, pb_o, pb_oe : std_logic_vector(7 downto 0);
begin

    core : entity work.PC1500_core
        port map (
            RESETn => RESETn, SYSCLK => SYSCLK, XTAL32K => XTAL32K,
            VA => VA, VB => VB, VM => VM, VDIS => VDIS,
            BFI => BFI, BRQ => BRQ, MI => MI, HINn => HINn, IRQ => IRQ,
            W0 => W0, W1 => W1, CMT_IN => CMT_IN,
            KEY_IN => KEY_IN,
            PA_I => PA, PA_O => pa_o, PA_OE => pa_oe,
            PB_I => PB, PB_O => pb_o, PB_OE => pb_oe,
            PC => PC, CMT_OUT => CMT_OUT, BUZZER => BUZZER,
            MOD_Y0 => MOD_Y0, MOD_Y2 => MOD_Y2, MOD_OD => MOD_OD, MOD_ME1 => MOD_ME1,
            MOD_DME0 => MOD_DME0, MOD_DME1 => MOD_DME1, MOD_PU => MOD_PU,
            MOD_PV => MOD_PV, MOD_POS => MOD_POS, MOD_AD => MOD_AD, MOD_RW => MOD_RW,
            MOD_DO => MOD_DO, MOD_DI => MOD_DI, MOD_DIE => MOD_DIE);

    -- Tri-state buffers
    BUF: for i in 0 to 7 generate
        PA(i) <= pa_o(i) when pa_oe(i) = '1' else 'Z';
        PB(i) <= pb_o(i) when pb_oe(i) = '1' else 'Z';
    end generate;

    -- Pull-ups on PB5 (uPD4990AC TP) and PB6 (DATA OUT): schematic 56 ohm to Vcc.
    -- pragma translate_off
    PB(5) <= 'H';
    PB(6) <= 'H';
    -- pragma translate_on

end architecture PC1500_arch;
