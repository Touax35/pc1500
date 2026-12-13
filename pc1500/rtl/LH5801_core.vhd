-- SPDX-License-Identifier: GPL-3.0-or-later
-- LH5801_core: the LH5801 CPU chip around the T5801 core. The pin-level
-- LH5801 entities (rtl/LH5801.vhd and ../LH5801.vhd) instantiate it.
--
-- Needs the T5801 sources (the sibling project T5801/src); see
-- tools/pc1500_rtl.sh, variable T5801_DIR.
--
-- What it adds to T5801 (pin functions from Chapter 2 of the manual, 2-2-4
-- and 2-3-4 to 2-3-7):
--   * pOS: the system clock output. One pOS period is CLK_PER_POS cycles of
--     clk. T5801 takes one machine cycle per enabled clock, so the core is
--     enabled for one clk at the end of each pOS period. The manual's
--     machine cycle is two pOS clocks; the core does not model that.
--   * WAIT: the WA flip-flop samples wWAIT on the falling edge of pOS and
--     holds the cycle while it is '1' (2-3-6).
--   * Timer clock: one TM_CEN pulse every 64 pOS periods (phiF = pOS / 64,
--     2-3-1).
--   * BRQ / BAK: BAK follows BRQ through two flip-flops and the CPU stops
--     while it is '1'. The buses are not released (no tri-state here: the
--     board has no second bus master).
--   * LCD: HA is a divider output, one period per HA_DIV pOS periods. HIN
--     advances an 8-phase counter; H(i) is '1' in phase i while DISP is set.
--     This is a digital stand-in: the manual gives no HA frequency and the
--     real H lines are multi-level (VA, VB, VM, VDIS), which are not modelled.
--   * OD: '0' in a read cycle of ME0 or ME1 (the memory output enable, as the
--     schematic uses it), '1' otherwise. D_oe is '1' in a write cycle.
--   * BF flip-flop (2-3-5): set when BFI is high, BFO = not BF. On the PC-1500
--     BFO is the enable of the address decoder (TC40H139 1G, active low), so
--     the board only works after BFI has been high once (the ON key). The
--     OFF instruction would reset BF; the T5801 core does not give it out, so
--     BF is only reset by power-up (the initial value). The T5801 BFO is not used.
-- Not modelled: CDV (the divider cannot be cleared), PPhi (held at '0').
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity LH5801_core is
    generic (
        CLK_PER_POS : positive := 8;     -- clk cycles per pOS period, at least 4 and even
        HA_DIV      : positive := 2560   -- pOS periods per HA period, even
    );
    port (
        clk    : in  std_logic;
        RESETn : in  std_logic;
        wWAIT  : in  std_logic;
        BRQ    : in  std_logic;
        NMI    : in  std_logic;
        MI     : in  std_logic;
        BFI    : in  std_logic;
        HIN    : in  std_logic;
        INN    : in  std_logic_vector(7 downto 0);
        D_in   : in  std_logic_vector(7 downto 0);

        pOS    : out std_logic;
        HA     : out std_logic;
        AD     : out std_logic_vector(15 downto 0);
        ME0    : out std_logic;
        ME1    : out std_logic;
        RWn    : out std_logic;
        D_out  : out std_logic_vector(7 downto 0);
        D_oe   : out std_logic;
        OD     : out std_logic;
        H      : out std_logic_vector(7 downto 0);
        PU     : out std_logic;
        PV     : out std_logic;
        DISP   : out std_logic;
        OPF    : out std_logic;
        BAK    : out std_logic;
        BFO    : out std_logic;
        Pphi   : out std_logic
    );
end entity LH5801_core;

architecture rtl of LH5801_core is
    constant HALF : natural := CLK_PER_POS / 2;

    signal cnt      : natural range 0 to CLK_PER_POS - 1 := 0;
    signal pos_r    : std_logic := '0';
    signal wa       : std_logic := '0';
    signal brq_a, brq_b : std_logic := '0';
    signal cen      : std_logic;
    signal tm_cen   : std_logic := '0';
    signal tm_cnt   : natural range 0 to 63 := 0;
    signal ha_cnt   : natural range 0 to HA_DIV / 2 - 1 := 0;
    signal ha_r     : std_logic := '0';
    signal hin_q    : std_logic := '0';
    signal phase    : unsigned(2 downto 0) := (others => '0');
    signal reset    : std_logic;
    signal bf_r     : std_logic := '0';

    signal rw_s, me0_s, me1_s : std_logic;
    signal disp_v, pu_v, pv_v : std_logic_vector(7 downto 0);
    signal mem      : std_logic;
begin
    reset <= not RESETn;

    -- pOS, the WA flip-flop, the timer tick, HA and the H phase counter.
    clocks : process (clk, RESETn)
    begin
        if RESETn = '0' then
            cnt <= 0; pos_r <= '0'; wa <= '0'; brq_a <= '0'; brq_b <= '0';
            tm_cnt <= 0; tm_cen <= '0'; ha_cnt <= 0; ha_r <= '0';
            hin_q <= '0'; phase <= (others => '0');
        elsif rising_edge(clk) then
            if cnt = CLK_PER_POS - 1 then cnt <= 0; else cnt <= cnt + 1; end if;
            if cnt = CLK_PER_POS - 1 then pos_r <= '1'; elsif cnt = HALF - 1 then pos_r <= '0'; end if;

            if cnt = HALF - 1 then wa <= wWAIT; end if;      -- falling edge of pOS

            brq_a <= BRQ; brq_b <= brq_a;

            tm_cen <= '0';
            if cnt = CLK_PER_POS - 1 then
                if tm_cnt = 63 then tm_cnt <= 0; tm_cen <= '1'; else tm_cnt <= tm_cnt + 1; end if;
                if ha_cnt = HA_DIV / 2 - 1 then ha_cnt <= 0; ha_r <= not ha_r; else ha_cnt <= ha_cnt + 1; end if;
            end if;

            hin_q <= HIN;
            if HIN = '1' and hin_q = '0' then phase <= phase + 1; end if;
        end if;
    end process clocks;

    -- BF flip-flop: set by BFI, also while RESETn is low.
    bf : process (clk)
    begin
        if rising_edge(clk) then
            if BFI = '1' then bf_r <= '1'; end if;
        end if;
    end process bf;

    cen <= '1' when (cnt = CLK_PER_POS - 1 and brq_b = '0') else '0';

    cpu : entity work.T5801
        port map (
            RESET   => reset,
            CLK     => clk,
            CEN     => cen,
            WAIT_In => wa,
            NMI     => NMI,
            MI      => MI,
            TM_CEN  => tm_cen,
            BFI     => BFI,
            INN     => INN,
            AD      => AD,
            D_In    => D_in,
            D_Out   => D_out,
            RW      => rw_s,
            ME0     => me0_s,
            ME1     => me1_s,
            OPF     => OPF,
            InstEnd => open,
            HALT    => open,
            BFO     => open,
            DISP    => disp_v,
            PU      => pu_v,
            PV      => pv_v,
            REG     => open
        );

    mem  <= me0_s or me1_s;
    RWn  <= rw_s;
    ME0  <= me0_s;
    ME1  <= me1_s;
    D_oe <= '1' when (rw_s = '0' and mem = '1' and brq_b = '0') else '0';
    OD   <= '0' when (rw_s = '1' and mem = '1') else '1';

    pOS  <= pos_r;
    HA   <= ha_r;
    BAK  <= brq_b;
    PU   <= pu_v(0);
    PV   <= pv_v(0);
    DISP <= disp_v(0);
    BFO  <= not bf_r;
    Pphi <= '0';

    gen_h : for i in 0 to 7 generate
        H(i) <= '1' when (disp_v(0) = '1' and to_integer(phase) = i) else '0';
    end generate gen_h;
end architecture rtl;
