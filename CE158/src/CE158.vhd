-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : CE158 / board
-- File                : T5810/CE158/src/CE158.vhd
-- Purpose             : SIMULATION MODEL of the Sharp CE-158 RS-232C / parallel
--                       interface for the PC-1500, reconstructed from the service
--                       manual schematic (photographs IMG_4651 to IMG_4666).
-- Documentation       : T5810/CE158/doc/CE158_connections.md (netlist, what was
--                       read, what was inferred, open points)
-- Testbench           : T5810/CE158/tb/tb_ce158.vhd
--
-- Memory map (ME1 unless stated; from the decoder and from the ROM disassembly):
--   D000-D00F (D000-D1FF)  LH5811 I/O controller  (TC40H138 Y0)
--   D200-D203 (D200-D3FF)  CDP1854A UART          (TC40H138 Y1, CS1 = A9)
--                          A0 = RSEL (0 data, 1 control/status), A1 = RD/WR (1 read)
--   DE00      (DE00-DFFF)  interrupt ID: D7 = not INT (TC40H138 Y7, TC40H368)
--   8000-9FFF  ME0         ROM SC613128A07 when PV = 1; PU selects the 8 KiB bank
-- LH5811 ports (from the schematic and the ROM code):
--   PA0 DTR out, PA1 RTS out, PA2 CTS in, PA3 CD in, PA4 DSR in, PA5 low battery in,
--   PA6, PA7 baud divider bits; PB0-PB6 Centronics DATA2-DATA8 (inverted),
--   PB7 BUSY in (inverted); PC0-PC4 baud divider bits, PC5 DATA1 (inverted),
--   PC6 STROBE (one-shot), PC7 INIT.
-- Analog values are `real` ports in volts. A line that is not connected is 0.0 V.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity CE158 is
    generic (
        -- See doc, "LH5811 chip select": the schematic drives pin 34 (ME0 in the
        -- data sheet pin list) with Y0 inverted, ties pin 35 (ME1) to GND and
        -- CS0, CS1 to VCC (service manual p. 21). The
        -- LH5810 RTL selects on its ME1 port (decision D9). TRUE connects the pin 34
        -- net to the RTL ME1 port, so the chip answers; FALSE connects by pin name.
        SELECT_ON_PIN34 : boolean := true;
        BATT_SOC0       : real    := 0.8;
        RS232_LOAD      : real    := 5.0e3      -- host receiver input resistance, ohm
    );
    port (
        -------------------------------------------------------------- 60-pin connector
        VCC      : in    real;                          -- PC-1500 supply, volts
        PHI_OS   : in    std_logic;                     -- pOS
        AD       : in    std_logic_vector(15 downto 0);
        D        : inout std_logic_vector(7 downto 0);
        ME1      : in    std_logic;
        RW       : in    std_logic;                     -- '1' = read
        DME0     : in    std_logic;                     -- from the PC-1500 LH5811
        PV       : in    std_logic;
        PU       : in    std_logic;
        INT      : inout std_logic;                     -- open drain, pulls up when active
        -------------------------------------------------------------- DB-25 (A) RS-232C
        TD_V     : out   real;                          -- pin 2
        RD_V     : in    real;                          -- pin 3
        RTS_V    : out   real;                          -- pin 4
        CTS_V    : in    real;                          -- pin 5
        DSR_V    : in    real;                          -- pin 6
        DCD_V    : in    real;                          -- pin 8
        DTR_V    : out   real;                          -- pin 20
        -------------------------------------------------------------- DB-25 (B) parallel
        DATA     : out   std_logic_vector(8 downto 1);  -- pins 2-9
        STROBE_n : out   std_logic;                     -- pin 1
        BUSY     : in    std_logic;                     -- pin 10 ('Z' = not connected)
        INIT_n   : out   std_logic;                     -- pin 11
        -------------------------------------------------------------- power
        V_ADAPTER  : in  real;                          -- EA-21A, 0.0 = not plugged
        POWER_SW   : in  std_logic;                     -- '1' = ON
        BATT_SOC_FORCE : in real := -1.0;               -- >= 0 sets the battery charge
        -------------------------------------------------------------- monitors (not pins)
        MON_VC_POS  : out real;                         -- converter Vc+
        MON_VC_NEG  : out real;                         -- converter Vc-
        MON_VDD     : out real;                         -- TA78L005 output
        MON_VBAT    : out real;                         -- battery pack terminal
        MON_I_CHG   : out real;                         -- charge current, mA
        MON_RESET   : out std_logic;                    -- LH5811 RESET (power-on reset)
        MON_UARTCLK : out std_logic                     -- HD14569B PE OUT (16 x baud)
    );
end entity CE158;

architecture board of CE158 is

    -- supplies
    signal vbat, vmain, i_chg, soc, vc_pos, vc_neg, vdd, por_vn : real;
    signal conv_on, lowbat, por_reset : std_logic;
    signal vcc_ok, vdd_ok             : std_logic;

    -- decode
    signal y138                 : std_logic_vector(7 downto 0);
    signal nand_y               : std_logic_vector(1 to 3);   -- TC40H010 outputs
    signal nand_a, nand_b, nand_c : std_logic_vector(1 to 3);
    signal nor_y                : std_logic_vector(1 to 3);   -- TC40H027 outputs
    signal nor_a, nor_b, nor_c  : std_logic_vector(1 to 3);
    signal ff_q, ff_qn          : std_logic_vector(1 to 2);
    signal buf_a, buf_y         : std_logic_vector(1 to 6);   -- TC40H368
    signal tpb, cs_lh           : std_logic;

    -- LH5811
    signal pa, pb               : std_logic_vector(7 downto 0);
    signal pc                   : std_logic_vector(7 downto 0);
    signal lh_int_n, lh_irq     : std_logic;
    signal pin34, pin35         : std_logic;
    signal me0_port, me1_port   : std_logic;
    signal lh_dme0, lh_dme1, lh_wait : std_logic;
    signal lh_cl0, lh_sd0       : std_logic;

    -- UART and baud rate
    signal osc_y, baud_clk      : std_logic;
    signal uart_sdo, uart_sdi   : std_logic;
    signal uart_da_n, uart_int_n, uart_thre_n, uart_rts_n, uart_fe, uart_peoe : std_logic;
    signal div_a, div_b         : std_logic_vector(3 downto 0);
    signal div_q                : std_logic;

    -- RS-232 receivers
    signal rx_rd, rx_cts, rx_dcd, rx_dsr : std_logic;

    -- Centronics
    signal ls1_a, ls1_y, ls2_a, ls2_y : std_logic_vector(1 to 6);
    signal busy_in              : std_logic;
    signal strobe_va            : real;

begin

    vcc_ok <= '1' when VCC > 4.0 else '0';
    vdd_ok <= '1' when vdd > 4.5 else '0';

    ------------------------------------------------------------------ power
    u_power : entity work.CE158_power
        generic map (SOC0 => BATT_SOC0)
        port map (V_ADAPTER => V_ADAPTER, VCC => VCC, SW_ON => POWER_SW,
                  SOC_FORCE => BATT_SOC_FORCE, VBAT => vbat, VMAIN => vmain,
                  I_CHG_MA => i_chg, SOC => soc, VC_POS => vc_pos, VC_NEG => vc_neg,
                  VDD => vdd, CONV_ON => conv_on, LOWBAT => lowbat);

    u_por : entity work.CE158_por
        port map (VCC => VCC, VN => por_vn, RESET => por_reset);

    ------------------------------------------------------------------ decode
    -- TC40H010: gate 1 = oscillator (pins 1, 2, 13 -> 12); modelled whole in
    --           CE158_osc (u_osc), so its inputs are tied off here
    --           gate 2 = ROM chip select: NAND(A15, PV, DME0) (pins 4, 5, 3 -> 6)
    --           gate 3 = NAND(A15, A14, A12) to TC40H138 G2A and UART CS2 (pins 11, 10, 9 -> 8)
    nand_a <= ('1', AD(15), AD(15));
    nand_b <= ('1', PV,     AD(14));
    nand_c <= ('1', DME0,   AD(12));
    u_nand : entity work.TC40H010 port map (A => nand_a, B => nand_b, C => nand_c, Y => nand_y);

    -- TC40H138: A = A9, B = A10, C = A11, G1 = ME1, G2A = NAND(A15,A14,A12), G2B = A13
    --   -> enabled for D000-DFFF; Y0 = D000, Y1 = D200, Y7 = DE00
    u_138 : entity work.TC40H138
        port map (A => AD(11 downto 9), G1 => ME1, nG2A => nand_y(3), nG2B => AD(13), Y => y138);

    -- TC40H027: gate 1 = NOR(A13, A11, A10) (pins 2, 13, 1 -> 12), output not traced
    --           gate 2 = oscillator buffer, NOR(osc, GND, GND) (pins 3, 4, 5 -> 6)
    --           gate 3 = TPB = NOR(Y1, pOS, Q) (pins 11, 10, 9 -> 8)
    nor_a <= (AD(13), osc_y,     y138(1));
    nor_b <= (AD(11), '0',       PHI_OS);
    nor_c <= (AD(10), '0',       ff_q(1));
    u_nor : entity work.TC40H027 port map (A => nor_a, B => nor_b, C => nor_c, Y => nor_y);
    baud_clk <= nor_y(2);
    tpb      <= nor_y(3);

    -- TC40H074: FF 1 D = Y1, CK = pOS, PR = ME1, CL = VCC. Q -> TPB NOR, Q_n -> UART CS3
    --           (service manual p. 21 circuit diagram).
    --           FF 2 unused, inputs tied to VCC.
    u_ff : entity work.TC40H074
        port map (D => (y138(1), '1'), CK => (PHI_OS, '1'), PR_n => (ME1, '1'),
                  CL_n => ('1', '1'), Q => ff_q, Q_n => ff_qn);

    -- TC40H368: 1 = Y0 -> LH5811 pin 34 (ME0); 2, 3 = SDO -> 75188 TD (two inversions);
    --           4 = UART DA_n -> LH5811 IRQ; 5 unused; 6 = INT -> D7, enabled by Y7.
    buf_a <= (y138(0), uart_sdo, buf_y(2), uart_da_n, '0', INT);
    u_368 : entity work.TC40H368 port map (G1_n => '0', G2_n => y138(7), A => buf_a, Y => buf_y);
    cs_lh  <= buf_y(1);
    lh_irq <= buf_y(4);
    D(7)   <= buf_y(6);

    ------------------------------------------------------------------ ROM
    -- A0-A12 = AD0-AD12, A13 = PU, OE1 = A14, OE2 = A13, CS = NAND(A15, PV, DME0)
    u_rom : entity work.SC613128A07
        port map (A => PU & AD(12 downto 0), CS_n => nand_y(2), OE1_n => AD(14),
                  OE2_n => AD(13), D => D);

    ------------------------------------------------------------------ LH5811
    pin34 <= cs_lh;      -- Y0 inverted (TC40H368 pin 3) on pin 34 ("ME0")
    pin35 <= '0';        -- pin 35 tied to GND with W0 and W1
    me1_port <= pin34 when SELECT_ON_PIN34 else pin35;
    me0_port <= pin35 when SELECT_ON_PIN34 else pin34;

    pa <= (others => 'H');                       -- BLOCKR 150 kohm pull-ups
    pb <= (others => 'H');
    pa(2) <= rx_cts;
    pa(3) <= rx_dcd;
    pa(4) <= rx_dsr;
    pa(5) <= lowbat;
    pb(7) <= ls2_y(3);                           -- BUSY through an inverter

    u_lh5811 : entity work.LH5810
        port map (PHI_OS => PHI_OS, RESET => por_reset, PA => pa, PB => pb, PC => pc,
                  P_PHI => '0', CS0 => '1', CS1 => '1', nCS2 => '0',
                  RS => AD(3 downto 0), D => D, RW => RW, ME0 => me0_port, ME1 => me1_port,
                  DME0 => lh_dme0, DME1 => lh_dme1, W0 => '0', W1 => '0', WAIT_OUT => lh_wait,
                  INT_OUT => lh_int_n, IRQ => lh_irq, CL0 => lh_cl0, SD0 => lh_sd0,
                  CL1 => '0', SD1 => '0', LC => '0');

    -- INT pin: P-channel open drain, pulls the connector line up when active.
    INT <= '1' when lh_int_n = '0' else 'Z';

    ------------------------------------------------------------------ baud rate
    u_osc : entity work.CE158_osc port map (EN => POWER_SW, Y => osc_y);

    -- DP A1 = GND, A2 = PA6, A3 = PA7, A4 = PC0; DP B1..B4 = PC1..PC4; binary mode.
    -- N = 2 PA6 + 4 PA7 + 8 PC(4:0): UART clock = 153.6 kHz / N = 16 x baud.
    div_a <= pc(0) & pa(7) & pa(6) & '0';
    div_b <= pc(4 downto 1);
    u_div : entity work.HD14569B
        port map (CLK => baud_clk, DP_A => div_a, DP_B => div_b, CTL_A => '0', CTL_B => '0',
                  CF => '1', PE_OUT => div_q, Q => open);

    ------------------------------------------------------------------ UART
    u_uart : entity work.CDP1854A
        port map (CLEAR_n => '1', CS1 => AD(9), CS2_n => nand_y(3), CS3 => ff_qn(1),
                  RD_WR => AD(1), RSEL => AD(0), TPB => tpb, TBUS => D, RBUS => D,
                  TCLOCK => div_q, RCLOCK => div_q, SDI => uart_sdi, SDO => uart_sdo,
                  CTS_n => '0', ES_n => '1', PSI_n => '1', RTS_n => uart_rts_n,
                  INT_n => uart_int_n, DA_n => uart_da_n, THRE_n => uart_thre_n,
                  FE => uart_fe, PE_OE => uart_peoe);

    ------------------------------------------------------------------ RS-232C
    u_td  : entity work.SN75188 generic map (R_LOAD => RS232_LOAD)
        port map (A => buf_y(3), B => '1', VCC_POS => vc_pos, VCC_NEG => vc_neg, VOUT => TD_V);
    u_dtr : entity work.SN75188 generic map (R_LOAD => RS232_LOAD)
        port map (A => pa(0), B => '1', VCC_POS => vc_pos, VCC_NEG => vc_neg, VOUT => DTR_V);
    u_rts : entity work.SN75188 generic map (R_LOAD => RS232_LOAD)
        port map (A => pa(1), B => '1', VCC_POS => vc_pos, VCC_NEG => vc_neg, VOUT => RTS_V);

    u_rx_rd  : entity work.SN75189A port map (POWERED => vdd_ok, VIN => RD_V,  Y => rx_rd);
    u_rx_cts : entity work.SN75189A port map (POWERED => vdd_ok, VIN => CTS_V, Y => rx_cts);
    u_rx_dcd : entity work.SN75189A port map (POWERED => vdd_ok, VIN => DCD_V, Y => rx_dcd);
    u_rx_dsr : entity work.SN75189A port map (POWERED => vdd_ok, VIN => DSR_V, Y => rx_dsr);
    uart_sdi <= rx_rd;

    ------------------------------------------------------------------ Centronics
    -- SN74LS04 x 2 on VDD. LS1: DATA1 (PC5), DATA2-DATA6 (PB0-PB4).
    -- LS2: DATA7, DATA8 (PB5, PB6), BUSY -> PB7, INIT (PC7, two gates), 6th gate unused
    -- (the STROBE gate is inside CE158_strobe).
    busy_in <= 'H';                              -- 10 kohm pull-up to VDD
    busy_in <= BUSY;
    ls1_a <= (pc(5), pb(0), pb(1), pb(2), pb(3), pb(4));
    ls2_a <= (pb(5), pb(6), busy_in, pc(7), ls2_y(4), '0');
    u_ls1 : entity work.SN74LS04 port map (POWERED => vdd_ok, A => ls1_a, Y => ls1_y);
    u_ls2 : entity work.SN74LS04 port map (POWERED => vdd_ok, A => ls2_a, Y => ls2_y);
    DATA   <= ls2_y(2) & ls2_y(1) & ls1_y(6) & ls1_y(5) & ls1_y(4) & ls1_y(3) & ls1_y(2) & ls1_y(1);
    INIT_n <= ls2_y(5);

    u_strobe : entity work.CE158_strobe
        port map (PC6 => pc(6), VCC => VCC, POWERED => vdd_ok, VA => strobe_va, STROBE_n => STROBE_n);

    MON_VC_POS  <= vc_pos;
    MON_VC_NEG  <= vc_neg;
    MON_VDD     <= vdd;
    MON_VBAT    <= vbat;
    MON_I_CHG   <= i_chg;
    MON_RESET   <= por_reset;
    MON_UARTCLK <= div_q;

end architecture board;
