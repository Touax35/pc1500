-- SPDX-License-Identifier: GPL-3.0-or-later
-- LH5801_core: the LH5801 CPU chip around the cpu5801 core. The pin-level
-- LH5801 entities (components/rtl/LH5801.vhd and components/sim/LH5801.vhd) instantiate it.
--
-- Needs the cpu5801 sources (the sibling project cpu5801/src); see
-- tools/pc1500_rtl.sh, variable CPU5801_DIR.
--
-- What it adds to cpu5801 (pin functions from Chapter 2 of the manual, 2-2-4
-- and 2-3-4 to 2-3-7):
--   * pOS: the system clock output. One pOS period is CLK_PER_POS cycles of
--     clk. pOS falls when cnt goes to 0 and rises when cnt goes to HALF.
--   * Bus cycle (lh5810.pdf timing charts, photos IMG_4667 to IMG_4669).
--     One machine cycle is two pOS periods. The pOS edges of one cycle are
--     F0, R1, F1, R2:
--       F0  address, ME0 and ME1 become active (one clk later, tD).
--       R1  R/W goes low in a write cycle (one clk later).
--       F1  WA samples WAIT. A wait adds one pOS period: the cycle then
--           ends at the next rising edge after a falling edge with WAIT low.
--       R2  end of the cycle. One clk later (tF) R/W goes high. One clk
--           after that cpu5801 takes its enable: it latches the read data and
--           puts out the next address, and ME0 and ME1 go low. Nothing
--           changes on the pOS edges themselves, so a chip clocked by pOS
--           (the LH5810) never sees a bus signal change on its own edge.
--     ME0 and ME1 stay low from there to the next F0 (tWM, half a pOS
--     period). cpu5801 takes one machine cycle per enabled clock, so it
--     gets one enable per machine cycle, after R2.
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
--     OFF instruction would reset BF; the cpu5801 core does not give it out, so
--     BF is only reset by power-up (the initial value). The cpu5801 BFO is not used.
-- Not modelled: CDV (the divider cannot be cleared), PPhi (held at '0').
library IEEE;
library cpu5801;   -- the core (cpu5801 repository), compiled into its own library
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity LH5801_core is
    generic (
        CLK_PER_POS : positive := 8;     -- clk cycles per pOS period, at least 4 and even
        HA_DIV      : positive := 2560;  -- pOS periods per HA period, even
        V_Register  : integer  := 0      -- /= 0: the V register forms of the cpu5801 core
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
        Pphi   : out std_logic;

        -- Debug access of the cpu5801 core, for the .lht tests (components/tb/tb_lh5801_lht.vhd).
        -- Not pins: LH5801.vhd leaves them open. Layout of REG and DIR: cpu5801 lh5801_Pack.
        InstEnd : out std_logic;
        CycEnd  : out std_logic;   -- '1' for one clk: the machine cycle ends (the core's enable)
        HALT    : out std_logic;
        REG     : out std_logic_vector(127 downto 0);
        DIRSet  : in  std_logic                      := '0';
        DIR     : in  std_logic_vector(127 downto 0) := (others => '0')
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
    signal gap      : std_logic := '1';   -- from the end of a cycle to F0: ME off
    signal f1       : std_logic := '0';   -- F1 is past in this cycle
    signal rw_en    : std_logic := '0';   -- R1 is past: R/W may go low
    signal ending   : std_logic := '0';   -- this rising edge ends the cycle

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
            gap <= '1'; f1 <= '0'; rw_en <= '0'; ending <= '0';
        elsif rising_edge(clk) then
            if cnt = CLK_PER_POS - 1 then cnt <= 0; else cnt <= cnt + 1; end if;
            if cnt = CLK_PER_POS - 1 then pos_r <= '0'; elsif cnt = HALF - 1 then pos_r <= '1'; end if;

            if cnt = CLK_PER_POS - 1 then wa <= wWAIT; end if;  -- falling edge of pOS

            -- Bus cycle phases (see the header)
            if cnt = HALF - 1 then                      -- rising edge of pOS
                if f1 = '1' and wa = '0' and brq_b = '0' then
                    ending <= '1';                      -- R2
                end if;
            end if;
            if cnt = HALF then                          -- one clk after it
                if ending = '1' then
                    rw_en <= '0';                       -- R/W high (tF)
                elsif gap = '0' and f1 = '0' then
                    rw_en <= '1';                       -- R1
                end if;
            end if;
            if cnt = HALF + 1 and ending = '1' then     -- cpu5801 enabled now
                ending <= '0'; gap <= '1'; f1 <= '0';
            end if;
            if cnt = 0 then                             -- one clk after a falling edge
                if gap = '1' then gap <= '0';           -- F0: ME on
                else f1 <= '1';                         -- F1 (or a later one)
                end if;
            end if;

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

    -- One enable per machine cycle, two clk after the rising edge that ends it.
    -- WAIT_In stays '0' here: the wait is in the decision to end the cycle.
    cen <= '1' when (cnt = HALF + 1 and ending = '1') else '0';

    cpu : entity cpu5801.lh5801
        generic map (V_Register => V_Register)
        port map (
            RESET   => reset,
            CLK     => clk,
            CEN     => cen,
            WAIT_In => '0',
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
            InstEnd => InstEnd,
            HALT    => HALT,
            BFO     => open,
            DISP    => disp_v,
            PU      => pu_v,
            PV      => pv_v,
            REG     => REG,
            DIRSet  => DIRSet,
            DIR     => DIR
        );

    mem  <= (me0_s or me1_s) and not gap;
    RWn  <= '0' when (rw_s = '0' and rw_en = '1') else '1';
    ME0  <= me0_s and not gap;
    ME1  <= me1_s and not gap;
    D_oe <= '1' when (rw_s = '0' and mem = '1' and brq_b = '0') else '0';
    OD   <= '0' when (rw_s = '1' and mem = '1') else '1';

    CycEnd <= cen;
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
