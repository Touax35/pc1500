-- SPDX-License-Identifier: GPL-3.0-or-later
-- =============================================================================
-- PC1500.vhd : PC-1500 main board, structural top level
--
-- Netlist reconstructed from devices/pc1500/doc/manual/PC1500_Schematics.pdf,
-- page 154 ("5-1 PC-1500"), and cross-checked against the wiki memory map.
--
-- Memory map (from schematic decode):
--   0000-3FFF  Y0 (module connector)
--   4000-47FF  HM6116 user RAM          (TC40H138 Y0 -> CSn)
--   7000-77FF  display buffer           (TC40H138 Y6 -> TC40H139-2 G2)
--   7800-7BFF  system RAM 2x TC5514     (TC40H138 Y7 -> CE)
--   8000-BFFF  Y2 (module connector)
--   C000-FFFF  SC613128 system ROM      (TC40H139-1 Y3)
--
-- SIMULATION MODEL (not RTL). Uses the chip models in this directory.
-- Items marked TODO could not be read reliably from the schematic at the
-- resolution available; they are the best reading and must be verified.
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity PC1500 is
    port (
        RESETn    : in    std_logic;                      -- external reset, active low
        MODEL_CLK : in    std_logic;                      -- uPD4990AC sysclk (model only)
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

        KEY_IN    : inout std_logic_vector(7 downto 0);   -- key matrix returns (CPU INN)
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
        MOD_D     : inout std_logic_vector(7 downto 0);   -- data bus D0-D7 (the board bus itself)
        MOD_RW    : out   std_logic                       -- R/W ('1' = read)
    );
end entity PC1500;

architecture PC1500_arch of PC1500 is

    -- Internal buses and nets ---------------------------------------------
    signal ad        : std_logic_vector(15 downto 0);  -- address bus AD0-15
    -- data bus D0-7 (resolved). It is the connector port MOD_D, so a module on
    -- the connector drives and reads the same net.
    alias  dbus      : std_logic_vector(7 downto 0) is MOD_D;
    signal h         : std_logic_vector(7 downto 0);   -- CPU H0-H7 (LCD column)
    signal rwn       : std_logic;                      -- CPU R/W (1 = read, 0 = write)
    signal ram_rw    : std_logic;                      -- TC5514 R/W after diode OR
    signal me0, me1  : std_logic;
    signal od        : std_logic;
    signal pos       : std_logic;                      -- phi OS
    signal bfo       : std_logic;
    signal ha        : std_logic;
    signal disp      : std_logic;                      -- CPU DISP (schematic DIS)
    signal wait_s    : std_logic;
    signal nmi_s     : std_logic;
    signal int_out_s : std_logic;
    signal int_net   : std_logic;   -- INT / MI net (pull-down + LH5810 INT)
    signal int_pin   : std_logic;   -- LH5810 INT pin level (high = interrupt request)
    signal pu, pv    : std_logic;
    signal xl_s      : std_logic_vector(1 downto 0);
    signal opf_s, bak_s, pphi_s : std_logic;
    signal hin_n, mi_in, brq_in, bfi_in, va_in, vb_in, vm_in, vdis_in : std_logic;

    -- LH5810 I/O
    signal pc_s     : std_logic_vector(7 downto 0);
    signal dme0, dme1, w0_s, w1_s : std_logic;
    signal lh_reset : std_logic;
    signal cl0_s, sd0_s, cl1_s, sd1_s, lc_s : std_logic;

    -- Reset path
    signal reset_buf_i, reset_buf_o : std_logic_vector(5 downto 0);
    signal cpu_resetn : std_logic;

    -- Decode
    signal y138      : std_logic_vector(7 downto 0);   -- TC40H138, active low
    signal y139a     : std_logic_vector(3 downto 0);   -- TC40H139 sec.1, active low
    signal y139b     : std_logic_vector(3 downto 0);   -- TC40H139 sec.2, active low
    signal dec139a_1y : std_logic_vector(3 downto 0);
    signal dec139b_1y : std_logic_vector(3 downto 0);

    -- Display segments
    signal seg1, seg2, seg3, seg4 : std_logic_vector(40 downto 1);

    -- Misc
    signal buz_o    : std_logic_vector(3 downto 0);
    signal buf_unused : std_logic_vector(5 downto 0);
    signal rtc_dout, rtc_tp : std_logic;

begin

    -- =====================================================================
    -- Reset and clock path
    -- =====================================================================

    -- TC50H001F: buffer on the reset line. Only buffer 1 is used.
    u_reset_buf : entity work.TC50H001F
        port map (
            i => reset_buf_i,
            o => reset_buf_o
        );
    reset_buf_i <= "00000" & RESETn;
    cpu_resetn  <= reset_buf_o(0);
    buf_unused  <= reset_buf_o(5 downto 1) & "0";  -- unused buffer outputs (sink)

    -- LH5810 RESET is active high
    lh_reset <= not cpu_resetn;

    -- =====================================================================
    -- CPU (LH5801, pin-level stub)
    -- =====================================================================
    u_cpu : entity work.LH5801
        port map (
            clk    => MODEL_CLK,
            RESETn => cpu_resetn,
            XL     => xl_s,
            pOS    => pos,
            wWAIT  => wait_s,
            HA     => ha,
            AD     => ad,
            ME0    => me0,
            ME1    => me1,
            D      => dbus,
            INN    => KEY_IN,
            RWn    => rwn,
            NMI    => nmi_s,
            MI     => mi_in,
            HINn   => hin_n,
            H      => h,
            VA     => va_in,
            VB     => vb_in,
            VM     => vm_in,
            VDIS   => vdis_in,
            PU     => pu,
            PV     => pv,
            DISP   => disp,
            OPF    => opf_s,
            BAK    => bak_s,
            BRQ    => brq_in,
            OD     => od,
            Pphi   => pphi_s,
            BFO    => bfo,
            BFI    => bfi_in
        );

    -- Schematic inputs routed straight through from the top level
    -- Schematic (IMG_4641/4649): the LH5810 INT pin goes straight to the CPU MI input, with a
    -- 100 ohm pull-down to GND on the INT(IRQ) line; NMI is tied to GND. So the pin is active
    -- high: a P-channel open drain pulls it up, the resistor holds it low when idle. The RTL
    -- output INT_OUT is the inverse of that pin level (decision D7 wrote it as active low), so
    -- the pin level is "not INT_OUT". MI is the connector's option interrupt, ORed in.
    -- Net INT = CPU MI pin: 100 ohm pull-down (weak 'L') plus the LH5810 INT output, which only
    -- pulls up (P-channel open drain) when asserted and is high impedance otherwise.
    int_net  <= 'L';
    int_net  <= '1' when int_out_s = '0' else 'Z';
    int_pin  <= int_net;
    mi_in    <= MI or int_pin;
    hin_n    <= ha;                          -- Service Manual: HIN and HA connected together; the HINn port is not used
    brq_in   <= BRQ;
    bfi_in   <= BFI;
    va_in    <= VA;
    vb_in    <= VB;
    vm_in    <= VM;
    vdis_in  <= VDIS;

    -- CPU NMI is driven by the open-drain LH5810 INT_OUT (active low).
    -- Its pull-up is modelled here.
    nmi_s <= '0';                            -- NMI is not driven by the LH5810 (owner decision D7: INT is the MI input)

    -- =====================================================================
    -- Address decode
    -- =====================================================================

    -- TC40H139 section 1: AD15:AD14 (1B=AD15, 1A=AD14), enabled by BFO (1G).
    -- Confirmed on the schematic (Schematics.pdf p.2): 1G = BFO, 1A = AD14, 1B = AD15.
    u_dec139a : entity work.TC40H139
        port map (
            nG1 => bfo,
            A1  => ad(14),
            B1  => ad(15),
            Y1  => dec139a_1y,
            nG2 => '1',
            A2  => '0',
            B2  => '0',
            Y2  => open
        );
    y139a <= dec139a_1y;

    -- TC40H138: AD13:AD11, enabled by ME0 (G1), and by 1Y1 (4000-7FFF) on G2A.
    -- G2B tied low.
    u_dec138 : entity work.TC40H138
        port map (
            A    => ad(13 downto 11),   -- A(2)=AD13, A(1)=AD12, A(0)=AD11
            G1   => me0,
            nG2A => y139a(1),
            nG2B => '0',
            Y    => y138
        );

    -- TC40H139 section 2: AD8 selects the two display pairs, enabled by
    -- the 7000-77FF select (TC40H138 Y6).
    -- Confirmed on the schematic: 2A = AD8, 2B = DME0, 2G = TC40H138 Y6. V2 = not 2Y2 and
    -- V3 = not 2Y3 (NAND with VGG), so the active-low outputs 2Y2/2Y3 are used as CE.
    u_dec139b : entity work.TC40H139
        port map (
            nG1 => '1',
            A1  => '0',
            B1  => '0',
            Y1  => dec139b_1y,
            nG2 => y138(6),
            A2  => ad(8),
            B2  => dme0,                     -- schematic: 2B = DME0
            Y2  => y139b
        );

    -- =====================================================================
    -- Memories
    -- =====================================================================

    -- System ROM SC613128 at C000-FFFF.
    -- Schematic: the ROM's OE1 pin is driven by DME0 (with a 560 ohm pull-down), so it is
    -- active high: nOE1 = not DME0. The chip select (Y3) goes to the other enable.
    u_rom : entity work.SC613128F
        port map (
            nOE0 => y139a(3),
            nOE1 => not dme0,                -- schematic: OE1 is active high, driven by DME0 (560 ohm to ground)
            A    => ad(13 downto 0),
            D    => dbus
        );

    -- User RAM HM6116 at 4000-47FF
    u_ram_user : entity work.HM6116
        port map (
            A   => ad(10 downto 0),
            IO  => dbus,
            CSn => y138(0),
            OEn => od,
            WEn => rwn
        );

    -- System RAM: 2x TC5514 (4-bit each) at 7800-7BFF.
    -- R/W is a diode OR of the CPU R/W and AD10, so a write needs both low:
    -- the upper 1 KB (7C00-7FFF) is read-only.
    ram_rw <= rwn or ad(10);

    u_sys_ram_lo : entity work.TC5514
        port map (
            A   => ad(9 downto 0),
            IO  => dbus(3 downto 0),
            CSn => y138(7),
            RW  => ram_rw
        );

    u_sys_ram_hi : entity work.TC5514
        port map (
            A   => ad(9 downto 0),
            IO  => dbus(7 downto 4),
            CSn => y138(7),
            RW  => ram_rw
        );

    -- =====================================================================
    -- LCD: four SC882G drivers feeding the LF8082GE panel
    -- Pair select: chips 1-2 on AD8=0, chips 3-4 on AD8=1 (y139b).
    -- Pairing from the service manual (4-1): chips 1 and 3 on V2, chips 2 and 4 on V3.
    -- Which chip of a pair takes D0-D3 and which D4-D7 is not read from the schematic:
    -- chips 1 and 2 take D0-D3, chips 3 and 4 take D4-D7 (open point).
    -- =====================================================================
    u_lcd1 : entity work.SC882G
        port map (
            S   => seg1,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DIO => dbus(3 downto 0),
            RW  => rwn,
            CE  => y139b(2),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1)   -- B8..B1 as wired
        );

    u_lcd2 : entity work.SC882G
        port map (
            S   => seg2,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DIO => dbus(3 downto 0),
            RW  => rwn,
            CE  => y139b(3),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1)   -- B8..B1 as wired
        );

    u_lcd3 : entity work.SC882G
        port map (
            S   => seg3,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DIO => dbus(7 downto 4),
            RW  => rwn,
            CE  => y139b(2),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1)   -- B8..B1 as wired
        );

    u_lcd4 : entity work.SC882G
        port map (
            S   => seg4,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DIO => dbus(7 downto 4),
            RW  => rwn,
            CE  => y139b(3),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1)   -- B8..B1 as wired
        );

    u_panel : entity work.LF8082GE
        port map (
            H     => h,
            DP1_S => seg1,
            DP2_S => seg2,
            DP3_S => seg3,
            DP4_S => seg4
        );

    -- =====================================================================
    -- I/O: LH5810 (also marked LH5811) with the key matrix and cassette
    -- Tech Ref p.97: the port uses AD0-3, AD12-13 and DME1 and its registers are at F000-F00F
    -- of the ME1 area; the pin table (p.114) gives RS0 = AD0 ... RS3 = AD3 (so the register
    -- code RS3:RS0 equals the address low nibble: IF = F00B, OPC = F008, PA = F00E, ...).
    -- On the PC-1500 CS0 = AD12 and CS1 = AD13 (p.114 lists them the other way round for the
    -- CE-150); the decode is symmetrical, so it does not matter.
    -- =====================================================================
    u_io : entity work.LH5810
        port map (
            PHI_OS   => pos,
            RESET    => lh_reset,
            PA       => PA,
            PB       => PB,
            PC       => pc_s,
            P_PHI    => '0',                 -- tied to GND on the board (IMG_4649): no OPC latch from the bus
            CS0      => ad(12),
            CS1      => ad(13),
            nCS2     => y139a(3),            -- schematic: Y3 through a diode
            RS       => ad(3 downto 0),      -- Tech Ref p.97/114: RS3:RS0 = AD3:AD0
            D        => dbus,
            RW       => rwn,
            ME0      => me0,
            ME1      => me1,
            DME0     => dme0,
            DME1     => dme1,
            W0       => w0_s,
            W1       => w1_s,
            WAIT_OUT => wait_s,
            INT_OUT  => int_out_s,
            IRQ      => IRQ,
            CL0      => cl0_s,
            SD0      => sd0_s,
            CL1      => cl1_s,
            SD1      => CMT_IN,
            LC       => lc_s
        );

    w0_s  <= W0;
    w1_s  <= W1;
    lc_s  <= '0';                            -- TODO: LC is unused in this design
    cl1_s <= '0';                            -- TODO: CL1 source

    PC      <= pc_s;
    CMT_OUT <= sd0_s;

    -- =====================================================================
    -- Real-time clock uPD4990AC, driven from LH5810 PC
    -- Read on IMG_4649: DATA IN = PC0, STB = PC1, CLK = PC2, C0 = PC3 (also OUT ENBL), C1 = PC4,
    -- C2 = PC5; CS is pulled up by 100 ohm and pulled down by the reset transistor (always 1
    -- here); TP goes to PB5 and DATA OUT to PB6, each with a pull-up (PockEmul agrees).
    -- =====================================================================
    u_rtc : entity work.uPD4990AC
        port map (
            sysclk => MODEL_CLK,
            C      => pc_s(5 downto 3),
            STB    => pc_s(1),
            CS     => '1',
            DIN    => pc_s(0),
            CLK    => pc_s(2),
            DOUT   => rtc_dout,              -- to PB6 through a pull-up
            TP     => rtc_tp,
            OE     => pc_s(3),                -- OUT ENBL is tied to C0
            XTAL   => XTAL32K
        );

    PB(5) <= '0' when rtc_tp = '0' else 'H';     -- TP, pull-up (schematic 56 ohm to Vcc)
    PB(6) <= '0' when rtc_dout = '0' else 'H';   -- DATA OUT (PockEmul pc1500.cpp: PB5 = TP, PB6 = DATA)

    -- =====================================================================
    -- Buzzer gate: TC40H000F gate, one input tied to VGG, the other pulled up to Vcc through
    -- 100 ohm and pulled low through DAP202 diodes: one from LH5810 PC6 (read on the
    -- photographs IMG_4641/4648; PC7 goes to the connector). The second diode source is open.
    -- =====================================================================
    u_buzzer_gate : entity work.TC40H000F
        port map (
            a => "111" & pc_s(6),  -- schematic: diode from PC6
            b => "1111",
            o => buz_o
        );
    BUZZER <= buz_o(0);

    -- =====================================================================
    -- Module connector (expansion) outputs
    -- =====================================================================
    MOD_Y0   <= y139a(0);
    MOD_Y2   <= y139a(2);
    MOD_OD   <= od;
    MOD_ME1  <= me1;
    MOD_DME0 <= dme0;
    MOD_DME1 <= dme1;
    MOD_PU   <= pu;
    MOD_PV   <= pv;
    MOD_POS  <= pos;
    MOD_AD   <= ad;
    MOD_RW   <= rwn;

end architecture PC1500_arch;
