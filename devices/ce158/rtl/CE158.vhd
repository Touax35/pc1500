-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : CE158 / rtl
-- File                : devices/ce158/rtl/CE158.vhd
-- Purpose             : Synthesisable version of devices/ce158/sim/CE158.vhd, the Sharp CE-158
--                       RS-232C / parallel interface for the PC-1500.
-- Documentation       : devices/ce158/doc/CE158_connections.md (the netlist; this file
--                       changes no net), devices/ce158/rtl/README.md
-- Testbench           : devices/ce158/tb/tb_ce158_rtl.vhd (against the simulation model)
--
-- Memory map (as the simulation model):
--   D000-D00F (D000-D1FF)  ME1  LH5811 I/O controller  (TC40H138 Y0)
--   D200-D203 (D200-D3FF)  ME1  CDP1854A UART          (TC40H138 Y1, CS1 = A9)
--   DE00      (DE00-DFFF)  ME1  interrupt ID: D7 = not INT (TC40H138 Y7)
--   8000-9FFF              ME0  ROM SC613128A07 when PV = 1 (DME0); PU = bank
--
-- Differences from the simulation model:
--   * Digital only. There is no battery, converter, regulator or power switch:
--     the board is always on. The low-battery detector output is the LOWBAT
--     port (PA5), default '0' (battery good).
--   * clk is a new port. The UART, the baud rate divider, the oscillator, the
--     STROBE one-shot and the ROM run on it. The LH5811 (components/rtl/LH5810.vhd)
--     runs on PHI_OS as on the board.
--   * RESET replaces the RC power-on reset: the LH5811 RESET and the UART CLEAR
--     (the simulation model starts the UART cleared at time 0).
--   * The connector data bus is split: DI, DO and DOE. DOE = '1' when one of the
--     chips drives the bus. A read of DE00 drives only D7 on the real board; here
--     DO(6:0) = '1'.
--   * INT is split. INT_O = '1' when the LH5811 asks for an interrupt (its
--     P-channel output pulls the connector line up). INT_I is the level of the
--     connector line, read back at DE00.
--   * The RS-232 lines are logic levels on the TTL side of the SN75188 and
--     SN75189A. TXD and RXD: '1' = mark (idle). DTR_O, RTS_O, CTS_I, DSR_I and
--     DCD_I: '1' = the line is on (positive).
--   * The STROBE pulse is a counter of STROBE_NS (the RC one-shot gives 21 us).
--   * MON_UARTCLK (HD14569B PE OUT, 16 x baud) and MON_UART_CR (the UART control
--     register) are not pins. The PTY bridge of the simulation uses them.
--   * No tri-state. The LH5811 is LH5810_core (components/rtl/LH5810.vhd), with split
--     pins. Each PA and PB pin value is computed: the LH5811 output when its
--     direction bit is 1, else the input that drives the pin, else '1' (the
--     BLOCKR pull-ups).
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity CE158 is
    generic (
        -- See ../doc/CE158_connections.md, "LH5811 chip select": TRUE connects the
        -- pin 34 net (Y0 inverted) to the RTL ME1 port, so the chip answers.
        SELECT_ON_PIN34 : boolean  := true;
        CLK_HZ          : positive := 100_000_000;
        F_OSC           : positive := 153_600;
        STROBE_NS       : positive := 21_000
    );
    port (
        clk      : in  std_logic;
        RESET    : in  std_logic;                       -- '1' = power-on reset
        -------------------------------------------------------------- 60-pin connector
        PHI_OS   : in  std_logic;                       -- pOS
        AD       : in  std_logic_vector(15 downto 0);
        DI       : in  std_logic_vector(7 downto 0);
        DO       : out std_logic_vector(7 downto 0);
        DOE      : out std_logic;
        ME1      : in  std_logic;
        RW       : in  std_logic;                       -- '1' = read
        DME0     : in  std_logic;                       -- from the PC-1500 LH5811
        PV       : in  std_logic;
        PU       : in  std_logic;
        INT_I    : in  std_logic;                       -- level of the INT line
        INT_O    : out std_logic;                       -- '1' = pull the INT line up
        -------------------------------------------------------------- RS-232C, logic levels
        TXD      : out std_logic;                       -- pin 2, '1' = mark
        RXD      : in  std_logic;                       -- pin 3, '1' = mark
        RTS_O    : out std_logic;                       -- pin 4, '1' = on
        CTS_I    : in  std_logic;                       -- pin 5, '1' = on
        DSR_I    : in  std_logic;                       -- pin 6, '1' = on
        DCD_I    : in  std_logic;                       -- pin 8, '1' = on
        DTR_O    : out std_logic;                       -- pin 20, '1' = on
        -------------------------------------------------------------- parallel
        DATA     : out std_logic_vector(8 downto 1);
        STROBE_n : out std_logic;
        BUSY     : in  std_logic;                       -- '1' = busy (or not connected)
        INIT_n   : out std_logic;
        -------------------------------------------------------------- power
        LOWBAT   : in  std_logic := '0';                -- '1' = battery low (PA5)
        -------------------------------------------------------------- monitors (not pins)
        MON_UARTCLK : out std_logic;                    -- HD14569B PE OUT (16 x baud)
        MON_UART_CR : out std_logic_vector(7 downto 0)  -- CDP1854A control register
    );
end entity CE158;

architecture rtl of CE158 is

    -- decode
    signal y138                 : std_logic_vector(7 downto 0);
    signal nand_rom, nand_dec   : std_logic;   -- TC40H010 gates 2 and 3
    signal ff_q                 : std_logic := '1';   -- TC40H074 flip-flop 1
    signal pos_d                : std_logic := '0';
    signal tpb, cs_lh           : std_logic;

    -- LH5811
    signal pa, pb               : std_logic_vector(7 downto 0);   -- pin values
    signal pa_ext, pb_ext       : std_logic_vector(7 downto 0);   -- pin values when the LH5811 does not drive
    signal lh_pa_o, lh_pa_oe    : std_logic_vector(7 downto 0);
    signal lh_pb_o, lh_pb_oe    : std_logic_vector(7 downto 0);
    signal lh_do                : std_logic_vector(7 downto 0);
    signal pc                   : std_logic_vector(7 downto 0);
    signal lh_int_n, lh_irq     : std_logic;
    signal me0_port, me1_port   : std_logic;
    signal lh_oe                : std_logic;

    -- UART and baud rate
    signal osc_tick, div_q      : std_logic;
    signal uart_sdo, uart_da_n  : std_logic;
    signal uart_rbus            : std_logic_vector(7 downto 0);
    signal uart_oe              : std_logic;
    signal uart_cs3             : std_logic;
    signal uart_clear_n         : std_logic;
    signal div_a, div_b         : std_logic_vector(3 downto 0);

    -- ROM
    signal rom_d                : std_logic_vector(7 downto 0);
    signal rom_oe               : std_logic;

    -- interrupt ID
    signal id_oe                : std_logic;

    -- Logic level of a pin with a pull-up: anything but a strong or weak 0 is 1.
    function hi (x : std_logic) return std_logic is
    begin
        if x = '0' or x = 'L' then return '0'; else return '1'; end if;
    end function;

begin

    ------------------------------------------------------------------ decode
    -- TC40H010 gate 2: ROM chip select NAND(A15, PV, DME0).
    -- TC40H010 gate 3: NAND(A15, A14, A12) to TC40H138 G2A and UART CS2.
    nand_rom <= not (AD(15) and PV and DME0);
    nand_dec <= not (AD(15) and AD(14) and AD(12));

    -- TC40H138: A = A9, B = A10, C = A11, G1 = ME1, G2A = NAND above, G2B = A13
    u_138 : entity work.TC40H138
        port map (A => AD(11 downto 9), G1 => ME1, nG2A => nand_dec, nG2B => AD(13), Y => y138);

    -- TC40H074 flip-flop 1: D = Y1, CK = pOS, PR = ME1. The preset is synchronous
    -- here: ME1 low sets Q at the next clk.
    -- TC40H027 gate 3: TPB = NOR(Y1, pOS, Q). UART CS3 = Q_n.
    process (clk)
    begin
        if rising_edge(clk) then
            pos_d <= PHI_OS;
            if ME1 = '0' then
                ff_q <= '1';
            elsif pos_d = '0' and PHI_OS = '1' then
                ff_q <= y138(1);
            end if;
        end if;
    end process;
    tpb      <= not (y138(1) or PHI_OS or ff_q);
    uart_cs3 <= not ff_q;

    -- TC40H368: buffer 1 = Y0 -> LH5811 pin 34; buffer 4 = UART DA_n -> LH5811 IRQ;
    -- buffer 6 = INT -> D7, enabled by Y7. All buffers invert.
    cs_lh  <= not y138(0);
    lh_irq <= not uart_da_n;
    id_oe  <= not y138(7);

    ------------------------------------------------------------------ ROM
    -- A0-A12 = AD0-AD12, A13 = PU, OE1 = A14, OE2 = A13, CS = NAND(A15, PV, DME0)
    u_rom : entity work.SC613128A07
        port map (clk => clk, A => PU & AD(12 downto 0), CS_n => nand_rom,
                  OE1_n => AD(14), OE2_n => AD(13), D => rom_d, DOE => rom_oe);

    ------------------------------------------------------------------ LH5811
    me1_port <= cs_lh when SELECT_ON_PIN34 else '0';   -- pin 35 is tied to GND
    me0_port <= '0'   when SELECT_ON_PIN34 else cs_lh;

    -- Port pins. Some are inputs driven by the board; the others read 1 through
    -- the BLOCKR pull-ups when the LH5811 does not drive them (direction bit 0).
    pa_ext <= "11" & LOWBAT & (not DSR_I) & (not DCD_I) & (not CTS_I) & "11";
    --        PA7-6  PA5: low-battery detector (no battery: keep 0)
    --                        PA4-PA2: SN75189A, line on -> 0
    pb_ext <= (not BUSY) & "1111111";            -- PB7: BUSY through an SN74LS04 gate
    PIN: for i in 0 to 7 generate
        pa(i) <= lh_pa_o(i) when lh_pa_oe(i) = '1' else pa_ext(i);
        pb(i) <= lh_pb_o(i) when lh_pb_oe(i) = '1' else pb_ext(i);
    end generate;

    -- The LH5811 data pins take DI from the connector; CS0 = CS1 = 1, CS2 = 0 on the board.
    u_lh5811 : entity work.LH5810_core
        port map (PHI_OS => PHI_OS, RESET => RESET,
                  PA_I => pa, PA_O => lh_pa_o, PA_OE => lh_pa_oe,
                  PB_I => pb, PB_O => lh_pb_o, PB_OE => lh_pb_oe, PC => pc,
                  P_PHI => '0', CS0 => '1', CS1 => '1', nCS2 => '0',
                  RS => AD(3 downto 0), D_I => DI, D_O => lh_do, D_OE => lh_oe,
                  RW => RW, ME0 => me0_port, ME1 => me1_port,
                  DME0 => open, DME1 => open, W0 => '0', W1 => '0', WAIT_OUT => open,
                  INT_OUT => lh_int_n, IRQ => lh_irq,
                  CL0_I => '0', CL0_O => open, CL0_OE => open, SD0 => open,
                  CL1 => '0', SD1 => '0', LC => '0');

    INT_O <= '1' when lh_int_n = '0' else '0';

    ------------------------------------------------------------------ baud rate
    u_osc : entity work.CE158_osc
        generic map (CLK_HZ => CLK_HZ, F_OSC => F_OSC)
        port map (clk => clk, RESET => RESET, TICK => osc_tick);

    -- DP A1 = GND, A2 = PA6, A3 = PA7, A4 = PC0; DP B1..B4 = PC1..PC4; binary mode.
    -- '1' for an LH5811 pin that floats (pull-up).
    div_a <= hi(pc(0)) & hi(pa(7)) & hi(pa(6)) & '0';
    div_b <= hi(pc(4)) & hi(pc(3)) & hi(pc(2)) & hi(pc(1));
    u_div : entity work.HD14569B
        port map (clk => clk, CLK_EN => osc_tick, DP_A => div_a, DP_B => div_b,
                  CTL_A => '0', CTL_B => '0', CF => '1', PE_OUT => div_q, Q => open);

    ------------------------------------------------------------------ UART
    uart_clear_n <= not RESET;
    u_uart : entity work.CDP1854A
        port map (clk => clk, CLEAR_n => uart_clear_n, CS1 => AD(9), CS2_n => nand_dec,
                  CS3 => uart_cs3, RD_WR => AD(1), RSEL => AD(0), TPB => tpb,
                  TBUS => DI, RBUS => uart_rbus, RBUS_OE => uart_oe,
                  TCLOCK => div_q, RCLOCK => div_q, SDI => RXD, SDO => uart_sdo,
                  CTS_n => '0', ES_n => '1', PSI_n => '1', RTS_n => open,
                  INT_n => open, DA_n => uart_da_n, THRE_n => open,
                  FE => open, PE_OE => open, MON_CR => MON_UART_CR);

    ------------------------------------------------------------------ RS-232C
    -- SDO goes through TC40H368 buffers 2 and 3 (two inversions), then the SN75188
    -- inverts it to the line. On the logic side TXD = SDO.
    TXD   <= uart_sdo;
    DTR_O <= '1' when pa(0) = '0' else '0';     -- SN75188: PA0 = 0 drives the line on
    RTS_O <= '1' when pa(1) = '0' else '0';

    ------------------------------------------------------------------ Centronics
    -- SN74LS04 gates: DATA1 = not PC5, DATA2-DATA8 = not PB0-PB6, INIT = PC7 (two gates)
    DATA   <= not (hi(pb(6)) & hi(pb(5)) & hi(pb(4)) & hi(pb(3)) & hi(pb(2)) & hi(pb(1))
                   & hi(pb(0)) & hi(pc(5)));
    INIT_n <= hi(pc(7));
    u_strobe : entity work.CE158_strobe
        generic map (CLK_HZ => CLK_HZ, PULSE_NS => STROBE_NS)
        port map (clk => clk, PC6 => pc(6), STROBE_n => STROBE_n);

    ------------------------------------------------------------------ connector data bus
    DO <= rom_d                      when rom_oe = '1'  else
          uart_rbus                  when uart_oe = '1' else
          (not INT_I) & "1111111"    when id_oe = '1'   else
          hi(lh_do(7)) & hi(lh_do(6)) & hi(lh_do(5)) & hi(lh_do(4))
                                     & hi(lh_do(3)) & hi(lh_do(2)) & hi(lh_do(1)) & hi(lh_do(0));
    DOE <= rom_oe or uart_oe or id_oe or lh_oe;

    MON_UARTCLK <= div_q;

end architecture rtl;
