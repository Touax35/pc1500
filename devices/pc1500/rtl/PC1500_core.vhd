-- SPDX-License-Identifier: GPL-3.0-or-later
-- PC1500_core: main board with no tri-state. Synthesisable version of
-- devices/pc1500/sim/PC1500.vhd, built from the entities in components/rtl (chips, LH5801) and
-- from LH5810_core in components/rtl/LH5810.vhd. PC1500.vhd puts the real pins
-- around it.
--
-- Same netlist and same TODOs as the simulation model. Differences:
--   * MODEL_CLK is now SYSCLK: the clock of the RAM and ROM, and the sample
--     clock of the uPD4990AC. It must be much faster than the bus cycle.
--   * The internal data bus is a multiplexer: each device gives its data and
--     an enable, and the bus is the OR of the enabled data. Only one device
--     is enabled at a time. When no device is enabled, the bus reads 00.
--   * A bidirectional pin is split into _I (the pin value), _O (the value to
--     drive) and _OE ('1' = drive): PA and PB. KEY_IN is an input. The PB5
--     and PB6 pull-ups (uPD4990AC TP and DATA OUT) are in PC1500.vhd.
--   * The CPU is the cpu5801 core inside components/rtl/LH5801.vhd. HA is wired to HIN
--     (manual 2-3-7), so the HINn port is not used.
--   * INT_OUT is used as a plain signal: the LH5810 RTL drives '0' or '1'.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity PC1500_core is
    generic (
        CLK_PER_POS : positive := 8;                      -- SYSCLK cycles per pOS period (LH5801)
        HA_DIV      : positive := 2560;                   -- pOS periods per HA period (LH5801)
        REG_READ    : boolean  := false;                  -- RAM read registered (block RAM in an FPGA)
        PB_WAITS    : natural  := 16;                     -- pOS periods of wait in a read of F00FH, see wait_ins
        LCD_SEG     : boolean  := true;                   -- segment outputs of the SC882G. false: LCD not driven, display RAM in LUT RAM, see SC882G.vhd
        REG_DIN     : boolean  := false                   -- data bus to the CPU registered: breaks the logic loop of the cpu5801 M1 cycle
    );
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

        KEY_IN    : in    std_logic_vector(7 downto 0);   -- key matrix returns (CPU INN)
        PA_I      : in    std_logic_vector(7 downto 0);   -- LH5810 PA (key strobes): pin values
        PA_O      : out   std_logic_vector(7 downto 0);   --   values to drive
        PA_OE     : out   std_logic_vector(7 downto 0);   --   '1' = the bit drives
        PB_I      : in    std_logic_vector(7 downto 0);   -- LH5810 PB: pin values
        PB_O      : out   std_logic_vector(7 downto 0);   --   values to drive
        PB_OE     : out   std_logic_vector(7 downto 0);   --   '1' = the bit drives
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
        MOD_S     : out   std_logic_vector(3 downto 1);   -- S1 to S3, active low: 4800H, 5000H, 5800H (2 KB each), for the CE-155
        DISP_ON   : out   std_logic;                      -- CPU DISP pin (not a connector signal, for a debug port)
        MOD_DI    : in    std_logic_vector(7 downto 0) := (others => '0');  -- data from a module
        MOD_DIE   : in    std_logic := '0';               -- '1' = the module drives the data bus

        -- Display RAM, read-only port for a host picture (not a board signal).
        -- DISP_A is the offset of the Sail layout: 00-4F is 7600-764F, 50-9F is 7700-774F.
        -- DISP_D is the byte, at once (no latency).
        DISP_A    : in    std_logic_vector(7 downto 0) := (others => '0');
        DISP_D    : out   std_logic_vector(7 downto 0)
    );
end entity PC1500_core;

architecture PC1500_arch of PC1500_core is

    -- Internal buses and nets ---------------------------------------------
    signal ad        : std_logic_vector(15 downto 0);  -- address bus AD0-15
    signal dbus      : std_logic_vector(7 downto 0);   -- data bus D0-7 (OR of the enabled data)
    signal ext_bus   : std_logic_vector(7 downto 0);   -- data bus without the CPU drive
    signal cpu_din   : std_logic_vector(7 downto 0);   -- what the CPU reads: ext_bus, or ext_bus one SYSCLK later (REG_DIN)
    signal ext_bus_q : std_logic_vector(7 downto 0) := (others => '0');
    signal cpu_do    : std_logic_vector(7 downto 0);
    signal cpu_oe    : std_logic;
    signal rom_do    : std_logic_vector(7 downto 0);
    signal rom_oe    : std_logic;
    signal ram_do    : std_logic_vector(7 downto 0);
    signal ram_oe    : std_logic;
    signal sys_lo_do, sys_hi_do : std_logic_vector(3 downto 0);
    signal sys_lo_oe, sys_hi_oe : std_logic;
    type lcd_do_t is array (1 to 4) of std_logic_vector(4 downto 1);
    signal lcd_do    : lcd_do_t;
    signal lcd_oe    : std_logic_vector(1 to 4);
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
    signal wait_io   : std_logic;                      -- WAIT of the LH5810
    signal wait_ins  : std_logic;                      -- wait states in a read of F00FH
    signal pb_read   : std_logic;
    signal pb_pos_q  : std_logic := '0';
    signal pb_cnt    : natural range 0 to PB_WAITS := 0;
    signal nmi_s     : std_logic;
    signal int_out_s : std_logic;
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
    signal lh_do    : std_logic_vector(7 downto 0);
    signal lh_oe    : std_logic;
    signal lh_pb_o, lh_pb_oe : std_logic_vector(7 downto 0);
    signal cl0_oe   : std_logic;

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

    -- Display RAM read port
    signal disp_b    : std_logic_vector(8 downto 1);
    type disp_q_t is array (1 to 4) of std_logic_vector(4 downto 1);
    signal disp_q    : disp_q_t;

    -- Misc
    signal buz_o    : std_logic_vector(3 downto 0);
    signal buf_unused : std_logic_vector(5 downto 0);
    signal rtc_dout_oe, rtc_tp_oe : std_logic;   -- '1' = the uPD4990AC pulls DATA OUT / TP low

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
        generic map (CLK_PER_POS => CLK_PER_POS, HA_DIV => HA_DIV)
        port map (
            clk    => SYSCLK,
            RESETn => cpu_resetn,
            XL     => xl_s,
            pOS    => pos,
            wWAIT  => wait_s,
            HA     => ha,
            AD     => ad,
            ME0    => me0,
            ME1    => me1,
            D_in   => cpu_din,
            D_out  => cpu_do,
            D_oe   => cpu_oe,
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

    xl_s <= "00";                            -- crystal pins: not used by the shell

    -- REG_DIN: the cpu5801 core decodes D_in in the M1 cycle without a register, and its bus controls
    -- (write, mem_access, me1_space) go back to the memory enables. That is a logic loop, and in an
    -- FPGA it is not timed and can glitch (a stray RAM write). One register on the way to the CPU
    -- breaks it. The CPU reads D_in at the end of a bus cycle of CLK_PER_POS clocks, so one clock of
    -- delay does not matter.
    din_reg : process (SYSCLK)
    begin
        if rising_edge(SYSCLK) then ext_bus_q <= ext_bus; end if;
    end process din_reg;
    cpu_din <= ext_bus_q when REG_DIN else ext_bus;

    -- Schematic inputs routed straight through from the top level
    -- Schematic (IMG_4641/4649): the LH5810 INT pin goes straight to the CPU MI input, with a
    -- 100 ohm pull-down to GND on the INT(IRQ) line; NMI is tied to GND. So the pin is active
    -- high: a P-channel open drain pulls it up, the resistor holds it low when idle. The RTL
    -- output INT_OUT is the inverse of that pin level (decision D7 wrote it as active low), so
    -- the pin level is "not INT_OUT". MI is the connector's option interrupt, ORed in.
    int_pin  <= not int_out_s;
    mi_in    <= MI or int_pin;
    hin_n    <= ha;                          -- the manual (2-3-7) connects HA to HIN; the HINn port is not used
    brq_in   <= BRQ;
    bfi_in   <= BFI;
    va_in    <= VA;
    vb_in    <= VB;
    vm_in    <= VM;
    vdis_in  <= VDIS;

    -- CPU NMI is driven by the open-drain LH5810 INT_OUT (active low).
    -- The LH5810 RTL drives '0' or '1', so no pull-up is needed here.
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
            clk  => SYSCLK,
            nOE0 => y139a(3),
            nOE1 => not dme0,                -- schematic: OE1 is active high, driven by DME0 (560 ohm to ground)
            A    => ad(13 downto 0),
            D    => rom_do,
            DOE  => rom_oe
        );

    -- User RAM HM6116 at 4000-47FF
    u_ram_user : entity work.HM6116
        generic map (REG_READ => REG_READ)
        port map (
            clk => SYSCLK,
            A   => ad(10 downto 0),
            DI  => dbus,
            DO  => ram_do,
            DOE => ram_oe,
            CSn => y138(0),
            OEn => od,
            WEn => rwn
        );

    -- System RAM: 2x TC5514 (4-bit each) at 7800-7BFF.
    -- R/W is a diode OR of the CPU R/W and AD10, so a write needs both low:
    -- the upper 1 KB (7C00-7FFF) is read-only.
    ram_rw <= rwn or ad(10);

    u_sys_ram_lo : entity work.TC5514
        generic map (REG_READ => REG_READ)
        port map (
            clk => SYSCLK,
            A   => ad(9 downto 0),
            DI  => dbus(3 downto 0),
            DO  => sys_lo_do,
            DOE => sys_lo_oe,
            CSn => y138(7),
            RW  => ram_rw
        );

    u_sys_ram_hi : entity work.TC5514
        generic map (REG_READ => REG_READ)
        port map (
            clk => SYSCLK,
            A   => ad(9 downto 0),
            DI  => dbus(7 downto 4),
            DO  => sys_hi_do,
            DOE => sys_hi_oe,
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
        generic map (SEG_OUT => LCD_SEG)
        port map (
            clk => SYSCLK,
            S   => seg1,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DI  => dbus(3 downto 0),
            DO  => lcd_do(1),
            DOE => lcd_oe(1),
            RW  => rwn,
            CE  => y139b(2),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1),   -- B8..B1 as wired
            RD_B => disp_b,
            RD_Q => disp_q(1)
        );

    u_lcd2 : entity work.SC882G
        generic map (SEG_OUT => LCD_SEG)
        port map (
            clk => SYSCLK,
            S   => seg2,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DI  => dbus(3 downto 0),
            DO  => lcd_do(2),
            DOE => lcd_oe(2),
            RW  => rwn,
            CE  => y139b(3),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1),   -- B8..B1 as wired
            RD_B => disp_b,
            RD_Q => disp_q(2)
        );

    u_lcd3 : entity work.SC882G
        generic map (SEG_OUT => LCD_SEG)
        port map (
            clk => SYSCLK,
            S   => seg3,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DI  => dbus(7 downto 4),
            DO  => lcd_do(3),
            DOE => lcd_oe(3),
            RW  => rwn,
            CE  => y139b(2),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1),   -- B8..B1 as wired
            RD_B => disp_b,
            RD_Q => disp_q(3)
        );

    u_lcd4 : entity work.SC882G
        generic map (SEG_OUT => LCD_SEG)
        port map (
            clk => SYSCLK,
            S   => seg4,
            VA  => va_in,
            VB  => vb_in,
            DIS => disp,
            HA  => ha,
            DI  => dbus(7 downto 4),
            DO  => lcd_do(4),
            DOE => lcd_oe(4),
            RW  => rwn,
            CE  => y139b(3),
            B   => ad(7) & ad(6) & ad(5) & ad(0) & ad(4) & ad(3) & ad(2) & ad(1),   -- B8..B1 as wired
            RD_B => disp_b,
            RD_Q => disp_q(4)
        );

    -- Read port: DISP_A is 00-4F for 7600-764F (chips 1 and 3) and 50-9F for 7700-774F (chips 2 and 4).
    -- Chips 1 and 2 hold D0-D3, chips 3 and 4 hold D4-D7. B8..B1 is wired from AD7 AD6 AD5 AD0 AD4..AD1.
    disp_rd : process (all)
        variable a  : unsigned(7 downto 0);
        variable wa : std_logic_vector(7 downto 0);
    begin
        if unsigned(DISP_A) >= 16#50# then a := unsigned(DISP_A) - 16#50#; else a := unsigned(DISP_A); end if;
        wa := std_logic_vector(a);
        disp_b <= wa(7) & wa(6) & wa(5) & wa(0) & wa(4) & wa(3) & wa(2) & wa(1);
        if unsigned(DISP_A) >= 16#A0# then DISP_D <= (others => '0');
        elsif unsigned(DISP_A) >= 16#50# then DISP_D <= disp_q(4) & disp_q(2);
        else DISP_D <= disp_q(3) & disp_q(1);
        end if;
    end process disp_rd;

    u_panel : entity work.LF8082GE
        port map (
            H     => h,
            DP1_S => seg1,
            DP2_S => seg2,
            DP3_S => seg3,
            DP4_S => seg4
        );

    -- =====================================================================
    -- Data bus: the OR of the data of every enabled device. Only one device
    -- is enabled at a time; with none, the bus is 00.
    -- The CPU reads ext_bus, the bus without its own drive. Its D_out is the
    -- ALU result, and the ALU can take D_in, so "dbus" as D_in would make a
    -- logic loop. The CPU does not use D_in in a write cycle (on the real bus
    -- D_in would then be D_out itself), so the result is the same.
    -- =====================================================================
    dbus <= ext_bus or cpu_do when cpu_oe = '1' else ext_bus;

    bus_mux : process (all)
        variable v : std_logic_vector(7 downto 0);
        -- d when the enable is '1', else zeros
        function gate(d : std_logic_vector; en : std_logic) return std_logic_vector is
        begin
            if en = '1' then return d; else return (d'range => '0'); end if;
        end function gate;
    begin
        v := gate(MOD_DI, MOD_DIE)                                   -- MOD_DI: module connector
          or gate(rom_do, rom_oe) or gate(ram_do, ram_oe) or gate(lh_do, lh_oe)
          or (gate(sys_hi_do, sys_hi_oe) & gate(sys_lo_do, sys_lo_oe))
          or (gate(lcd_do(3), lcd_oe(3)) & gate(lcd_do(1), lcd_oe(1)))
          or (gate(lcd_do(4), lcd_oe(4)) & gate(lcd_do(2), lcd_oe(2)));
        ext_bus <= v;
    end process bus_mux;

    -- =====================================================================
    -- I/O: LH5810 (also marked LH5811) with the key matrix and cassette
    -- Tech Ref p.97: the port uses AD0-3, AD12-13 and DME1 and its registers are at F000-F00F
    -- of the ME1 area; the pin table (p.114) gives RS0 = AD0 ... RS3 = AD3 (so the register
    -- code RS3:RS0 equals the address low nibble: IF = F00B, OPC = F008, PA = F00E, ...).
    -- On the PC-1500 CS0 = AD12 and CS1 = AD13 (p.114 lists them the other way round for the
    -- CE-150); the decode is symmetrical, so it does not matter.
    -- =====================================================================
    -- Wait states in a read of F00FH (port PB, ME1). The cpu5801 core uses fewer cycles than the
    -- LH5801. The CE-150 ROM measures the cassette tones on PB2 with a loop of 38 pOS periods
    -- (BE36H and BE53H), and the core runs it in 23. The loop reads F00FH once in each turn, so
    -- 16 waits give 38 (they include the one wait of the LH5810). Other loops of the ROM stay too fast.
    -- PB_WAITS = 0 removes the wait states.
    pb_read  <= '1' when me1 = '1' and rwn = '1' and ad = x"F00F" else '0';
    wait_ins <= '1' when pb_read = '1' and pb_cnt < PB_WAITS else '0';
    wait_s   <= wait_io or wait_ins;
    pb_wait : process (SYSCLK)
    begin
        if rising_edge(SYSCLK) then
            pb_pos_q <= pos;
            if pb_read = '0' then
                pb_cnt <= 0;
            elsif pos = '0' and pb_pos_q = '1' and pb_cnt < PB_WAITS then
                pb_cnt <= pb_cnt + 1;
            end if;
        end if;
    end process pb_wait;

    u_io : entity work.LH5810_core
        port map (
            PHI_OS   => pos,
            RESET    => lh_reset,
            PA_I     => PA_I,
            PA_O     => PA_O,
            PA_OE    => PA_OE,
            PB_I     => PB_I,
            PB_O     => lh_pb_o,
            PB_OE    => lh_pb_oe,
            PC       => pc_s,
            P_PHI    => '0',                 -- tied to GND on the board (IMG_4649): no OPC latch from the bus
            CS0      => ad(12),
            CS1      => ad(13),
            nCS2     => y139a(3),            -- schematic: Y3 through a diode
            RS       => ad(3 downto 0),      -- Tech Ref p.97/114: RS3:RS0 = AD3:AD0
            D_I      => dbus,
            D_O      => lh_do,
            D_OE     => lh_oe,
            RW       => rwn,
            ME0      => me0,
            ME1      => me1,
            DME0     => dme0,
            DME1     => dme1,
            W0       => w0_s,
            W1       => w1_s,
            WAIT_OUT => wait_io,
            INT_OUT  => int_out_s,
            IRQ      => IRQ,
            CL0_I    => '0',                 -- CL0 is not connected: no external clock
            CL0_O    => cl0_s,
            CL0_OE   => cl0_oe,
            SD0      => sd0_s,
            CL1      => cl1_s,
            SD1      => CMT_IN,
            LC       => lc_s
        );

    w0_s  <= W0;
    w1_s  <= W1;
    lc_s  <= '0';                            -- TODO: LC is unused in this design
    -- CL1 is tied to CL0 on the PC-1500: the ROM times the cassette pulses with it (CLOAD, F00AH bit 7).
    cl1_s <= cl0_s when cl0_oe = '1' else '0';

    PC      <= pc_s;
    CMT_OUT <= sd0_s;

    -- =====================================================================
    -- Real-time clock uPD4990AC, driven from LH5810 PC
    -- Read on IMG_4649: DATA IN = PC0, STB = PC1, CLK = PC2, C0 = PC3 (also OUT ENBL), C1 = PC4,
    -- C2 = PC5; CS is pulled up by 100 ohm and pulled down by the reset transistor (always 1
    -- here); TP goes to PB5 and DATA OUT to PB6, each with a pull-up (PockEmul agrees).
    -- =====================================================================
    u_rtc : entity work.uPD4990AC_core
        port map (
            sysclk => SYSCLK,
            C      => pc_s(5 downto 3),
            STB    => pc_s(1),
            CS     => '1',
            DIN    => pc_s(0),
            CLK    => pc_s(2),
            DOUT_OE => rtc_dout_oe,          -- to PB6 through a pull-up
            TP_OE   => rtc_tp_oe,
            OE     => pc_s(3),                -- OUT ENBL is tied to C0
            XTAL   => XTAL32K
        );

    -- PB5 = TP and PB6 = DATA OUT (PockEmul pc1500.cpp), each with a pull-up
    -- (schematic 56 ohm to Vcc, in PC1500.vhd). The open-drain RTC outputs
    -- join the LH5810 drive: a pin that the uPD4990AC pulls low is driven '0'.
    pb_drive : process (all)
    begin
        PB_O  <= lh_pb_o;
        PB_OE <= lh_pb_oe;
        if rtc_tp_oe = '1' then
            PB_O(5) <= '0'; PB_OE(5) <= '1';
        end if;
        if rtc_dout_oe = '1' then
            PB_O(6) <= '0'; PB_OE(6) <= '1';
        end if;
    end process pb_drive;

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
    MOD_DO   <= dbus;
    MOD_S    <= y138(3 downto 1);
    DISP_ON  <= disp;

end architecture PC1500_arch;
