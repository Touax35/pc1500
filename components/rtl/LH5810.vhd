-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================
-- LH5810 / LH5811 I/O Port Controller
-- Based on Sharp LH5810/LH5811 Datasheet (Chapter 3)
--
-- Features modelled:
--   - 9 internal registers (G, MSK, IF, DDA, DDB, OPA, OPB, OPC, F)
--   - PA port (8-bit bidirectional, bit-programmable direction via DDA)
--   - PB port (8-bit bidirectional, bit-programmable direction via DDB)
--   - PC port (8-bit output latchable via PΦ clock)
--   - CPU wait control (W0/W1, ME0/ME1, DME0/DME1, WAIT)
--   - Serial data transmit / receive (SXO/SD0, SD1/CL1, CL0)
--   - Interrupt controller (IRQ, PB7, MSK register, IF register)
--   - Chip select logic (CS0, CS1, /CS2, RS0-RS3)
--   - Reset behaviour
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity LH5810_core is
    port (
        PHI_OS   : in    std_logic;                     -- pin 46  ΦOS basic clock input
        RESET    : in    std_logic;                     -- pin 44  active-high, ≥3 ΦOS cycles

        -- Ports
        PA_I     : in    std_logic_vector(7 downto 0);  -- pins 60,1-7: pin values
        PA_O     : out   std_logic_vector(7 downto 0);  --   OPA, the value to drive
        PA_OE    : out   std_logic_vector(7 downto 0);  --   DDA, '1' = bit drives
        PB_I     : in    std_logic_vector(7 downto 0);  -- pins 9-16: pin values
        PB_O     : out   std_logic_vector(7 downto 0);  --   OPB
        PB_OE    : out   std_logic_vector(7 downto 0);  --   DDB
        PC       : out   std_logic_vector(7 downto 0);  -- pins 18-25  (PC0-PC7)

        -- PΦ – latch clock for OPC register
        P_PHI    : in    std_logic;                     -- pin 17

        -- CPU bus
        CS0      : in    std_logic;                     -- pin 26  active-high
        CS1      : in    std_logic;                     -- pin 27  active-high
        nCS2     : in    std_logic;                     -- pin 28  active-low  (/CS2)
        RS       : in    std_logic_vector(3 downto 0);  -- pins 29-32  RS0-RS3
        D_I      : in    std_logic_vector(7 downto 0);  -- pins 52-59: bus values
        D_O      : out   std_logic_vector(7 downto 0);  --   read data
        D_OE     : out   std_logic;                     --   '1' = drive D (read cycle)
        RW       : in    std_logic;                     -- pin 33  '1'=read, '0'=write
        -- Memory enable inputs
        ME0      : in    std_logic;                     -- pin 34
        ME1      : in    std_logic;                     -- pin 35
        DME0     : out   std_logic;                     -- pin 40
        DME1     : out   std_logic;                     -- pin 41

        -- Wait condition inputs
        W0       : in    std_logic;                     -- pin 36
        W1       : in    std_logic;                     -- pin 37
        WAIT_OUT : out   std_logic;                     -- pin 42

        -- Interrupt
        INT_OUT  : out   std_logic;                     -- pin 43  open-drain / active-low
        IRQ      : in    std_logic;                     -- pin 45  interrupt request input

        -- Serial transmit
        CL0_I    : in    std_logic;                     -- pin 50  serial clock: pin value
        CL0_O    : out   std_logic;                     --   clock to drive
        CL0_OE   : out   std_logic;                     --   '1' = drive CL0
        SD0      : out   std_logic;                     -- pin 51  serial data out (SXO / SD0)

        -- Serial receive
        CL1      : in    std_logic;                     -- pin 47  serial receive clock
        SD1      : in    std_logic;                     -- pin 48  serial receive input

        -- Not used
        LC       : in    std_logic                      -- pin 49  not used
    );
end entity LH5810_core;

architecture RTL of LH5810_core is

    signal chip_select : std_logic;

    -- registers
    signal G_REG   : std_logic_vector(7 downto 0);  -- RS=1001 clock/wait ctrl
    signal MSK_REG : std_logic_vector(3 downto 0);  -- RS=1010 interrupt mask (bits 3:0)
    signal IF_REG  : std_logic_vector(3 downto 0);  -- RS=1011 interrupt flags (bits 3:0)
    -- The port registers are the core outputs themselves, so the pins of the
    -- wrapper change one delta cycle after the register, as a direct drive does.
    alias DDA_REG : std_logic_vector(7 downto 0) is PA_OE;  -- RS=1100 PA port direction
    alias DDB_REG : std_logic_vector(7 downto 0) is PB_OE;  -- RS=1101 PB port direction
    alias OPA_REG : std_logic_vector(7 downto 0) is PA_O;   -- RS=1110 PA port output latch
    alias OPB_REG : std_logic_vector(7 downto 0) is PB_O;   -- RS=1111 PB port output latch
    signal OPC_REG : std_logic_vector(7 downto 0);  -- RS=1000 PC port output latch
    signal F_REG   : std_logic_vector(6 downto 0);  -- RS=0111 modulation clock ctrl

    -- U and L registers (serial buffers)
    signal U_REG   : std_logic_vector(7 downto 0);
    signal L_REG   : std_logic_vector(7 downto 0);

    -- IF register bit aliases
    -- IF_REG(0) = IF0  set on rising edge of IRQ
    -- IF_REG(1) = IF1  set on rising edge of PB7
    -- IF_REG(2) = RD   set on serial receive complete  (read-only / auto-reset)
    -- IF_REG(3) = TD   set on serial transmit complete (read-only / auto-reset)
    alias IF0 : std_logic is IF_REG(0);
    alias IF1 : std_logic is IF_REG(1);
    alias RD  : std_logic is IF_REG(2);
    alias TD  : std_logic is IF_REG(3);

    -- G register field aliases
    -- G[2:0] = G2 G1 G0 – clock rate divider select
    -- G[3]              – clock source: 0=internal(ΦOS), 1=external(CLO)
    -- G[4]              – clock output enable (internal mode only)
    -- G[7:5] = G7 G6 G5 – wait time select (tP and tA)

    -- Serial state machine
    type serial_tx_state_t is (TX_IDLE, TX_START, TX_DATA, TX_STOP1, TX_STOP2, TX_DONE);
    type serial_rx_state_t is (RX_IDLE, RX_START, RX_DATA);

    signal tx_state   : serial_tx_state_t := TX_IDLE;
    signal rx_state   : serial_rx_state_t := RX_IDLE;
    signal tx_shift   : std_logic_vector(7 downto 0);
    signal rx_shift   : std_logic_vector(7 downto 0);
    signal tx_bitcnt  : integer range 0 to 7 := 0;
    signal rx_bitcnt  : integer range 0 to 7 := 0;

    -- Internal clock divider
    signal clk_div_cnt  : unsigned(11 downto 0) := (others => '0');
    -- External clock (G3 = 1): CL0 rising edges, counted by a second divider
    -- (lh5810.pdf p.70: "Clock derived from CL0", rate set by G2:G0)
    signal cl0_r        : std_logic := '0';   -- CL0 on the previous ΦOS edge
    signal cl0_rise     : std_logic;
    signal ext_cnt      : unsigned(11 downto 0) := (others => '0');
    signal ext_tick     : std_logic;          -- transmit clock edge, G3 = 1
    signal serial_clk   : std_logic := '0';   -- derived transmit clock
    signal serial_clk_r : std_logic := '0';

    -- Serial transmit data before modulation (SXO, lh5810.pdf p.69)
    signal SX0 : std_logic := '1';
    -- Modulation clocks (lh5810.pdf p.69 and p.72)
    signal FX  : std_logic;
    signal FY  : std_logic;

    -- Wait controller (lh5810.pdf p.70, p.75, p.76, p.84). Not affected by
    -- RESET (p.77 note: WAIT, DME0 and DME1 depend only on W0, ME0, W1, ME1).
    type wait_state_t is (W_IDLE, W_COUNT, W_DONE);
    signal wait_state : wait_state_t := W_IDLE;
    signal wait_k     : integer range 0 to 15 := 0;   -- ΦOS rising edges since R1
    signal wait_trig  : std_logic;    -- W0·ME0 + W1·ME1 + access to this chip
    signal wait_n     : integer range 1 to 14;        -- tP + tA, in t
    signal tp_whole   : integer range 1 to 2;         -- tP = tp_whole + 0.5 t
    signal tp_done    : std_logic := '0';             -- end of tP reached
    signal precharge  : std_logic;                    -- DME held low (tP)

    -- Edge detection
    signal irq_r  : std_logic := '0';
    signal pb7_r  : std_logic := '0';
    signal cl1_r  : std_logic := '0';
    signal sd1_r  : std_logic := '1';   -- SD1 on the previous ΦOS edge (idle = 1)
    signal p_phi_r : std_logic := '0';   -- PΦ sampled on the previous ΦOS edge

    -- Data bus drive
    alias  d_out     : std_logic_vector(7 downto 0) is D_O;
    signal d_drive   : std_logic;

    -- DME outputs

    -- Modulation clock for an F code: a divider tap, or 0 for an undefined code
    function mod_clock(code : std_logic_vector(2 downto 0); cnt : unsigned(11 downto 0))
        return std_logic is
    begin
        case code is
            when "000"  => return cnt(5);   -- Φ/64
            when "001"  => return cnt(6);   -- Φ/128
            when "010"  => return cnt(7);   -- Φ/256
            when "011"  => return cnt(8);   -- Φ/512
            when "100"  => return cnt(9);   -- Φ/1024
            when others => return '0';
        end case;
    end function mod_clock;

begin

    -- ============================================================
    -- Chip select decode
    -- ============================================================
    chip_select <= CS0 and CS1 and (not nCS2) and ME1;

    -- ============================================================
    -- PA and PB ports – bit-level direction. The wrapper LH5810 makes the pins.
    -- PA_O = OPA_REG and PA_OE = DDA_REG (aliases), the same for PB.
    -- DDA(i)='1' → PA(i) is output (driven from OPA_REG)
    -- DDA(i)='0' → PA(i) is input  (high-Z)
    -- ============================================================

    -- ============================================================
    -- PC port – always output, driven from OPC_REG
    -- ============================================================
    PC <= OPC_REG;

    -- ============================================================
    -- IRQ and PB7 samples for the interrupt edge detectors. They follow the
    -- pins on every ΦOS edge, also while RESET is held, so that a level
    -- held across the reset is not taken as a rising edge after it.
    -- ============================================================
    edge_sample_proc: process(PHI_OS)
    begin
        if rising_edge(PHI_OS) then
            irq_r <= IRQ;
            pb7_r <= PB_I(7);
        end if;
    end process edge_sample_proc;

    -- ============================================================
    -- Wait controller (lh5810.pdf p.70, p.75, p.76, p.84)
    --
    -- t is one ΦOS period (p.76). The wait condition is W0·ME0 + W1·ME1
    -- (p.75). An access to this chip (chip select, which includes ME1) also
    -- gives a wait, of one CPU machine cycle, and this takes precedence over
    -- W0/W1 (p.76 item 3).
    --
    --  * WAIT is active high. It rises as soon as the condition is 1.
    --  * The counter starts at the first ΦOS rising edge with the condition
    --    (R1). tP ends on the ΦOS falling edge tp_whole + 0.5 t after R1;
    --    DME0/DME1 rise there. WAIT is released on the rising edge
    --    R1 + (tP + tA). The CPU samples WAIT on ΦOS falling edges, so it
    --    sees tP + tA wait cycles, or one for an access to this chip.
    --  * After the release, WAIT stays low until the condition goes to 0.
    --  * DMEi = MEi, except that it is held low during tP of a W0/W1 wait
    --    on channel i (precharge). With no wait condition, or during an
    --    access to this chip, DMEi follows MEi.
    --
    --  G7 G6 G5 | tP   | tA    | tP + tA
    --   0  0  0 | 2.5t | 11.5t | 14t
    --   0  0  1 | 2.5t |  6.5t |  9t
    --   0  1  0 | 2.5t |  3.5t |  6t
    --   0  1  1 | 2.5t |  2.5t |  5t
    --   1  0  0 | 1.5t | 12.5t | 14t
    --   1  0  1 | 1.5t |  7.5t |  9t
    --   1  1  0 | 1.5t |  4.5t |  6t
    --   1  1  1 | 1.5t |  3.5t |  5t
    -- ============================================================
    wait_trig <= (W0 and ME0) or (W1 and ME1) or chip_select;

    tp_whole <= 2 when G_REG(7) = '0' else 1;

    with G_REG(7 downto 5) select
        wait_n <= 14 when "000" | "100",
                   9 when "001" | "101",
                   6 when "010" | "110",
                   5 when others;

    wait_rise_proc: process(PHI_OS)
        variable target : integer range 1 to 14;
    begin
        if rising_edge(PHI_OS) then
            if chip_select = '1' then
                target := 1;            -- one machine cycle for this chip
            else
                target := wait_n;
            end if;
            case wait_state is
                when W_IDLE =>
                    if wait_trig = '1' then
                        wait_state <= W_COUNT;  -- R1
                        wait_k     <= 0;
                    end if;
                when W_COUNT =>
                    if wait_trig = '0' then
                        wait_state <= W_IDLE;
                    elsif wait_k + 1 >= target then
                        wait_state <= W_DONE;   -- WAIT released
                    else
                        wait_k <= wait_k + 1;
                    end if;
                when W_DONE =>
                    if wait_trig = '0' then
                        wait_state <= W_IDLE;
                    end if;
            end case;
        end if;
    end process wait_rise_proc;

    -- End of tP: the ΦOS falling edge tp_whole + 0.5 t after R1
    wait_fall_proc: process(PHI_OS)
    begin
        if falling_edge(PHI_OS) then
            if wait_state = W_IDLE then
                tp_done <= '0';
            elsif wait_state = W_COUNT and wait_k = tp_whole then
                tp_done <= '1';
            end if;
        end if;
    end process wait_fall_proc;

    WAIT_OUT <= '1' when wait_trig = '1' and wait_state /= W_DONE else '0';

    -- Precharge: a W0/W1 wait is running and tP has not ended. During an
    -- access to this chip its own one-cycle wait replaces the W0/W1 wait,
    -- so there is no precharge and DME0/DME1 follow ME0/ME1 (owner
    -- decision, specification open point 15).
    precharge <= '1' when wait_state /= W_DONE and tp_done = '0' and chip_select = '0' else '0';

    DME0 <= ME0 and not (W0 and precharge);
    DME1 <= ME1 and not (W1 and precharge);

    -- ============================================================
    -- Main clocked process (rising edge of ΦOS)
    -- ============================================================
    main_proc: process(PHI_OS, RESET)
    begin
        if RESET = '1' then
            -- Reset state (section 3-4-4)
            -- All internal registers → 0
            G_REG   <= (others => '0');
            MSK_REG <= (others => '0');
            IF_REG  <= (others => '0');
            DDA_REG <= (others => '0');   -- PA → input mode
            DDB_REG <= (others => '0');   -- PB → input mode
            OPA_REG <= (others => '0');
            OPB_REG <= (others => '0');
            OPC_REG <= (others => '0');   -- PC → low level after reset
            F_REG   <= (others => '0');
            U_REG   <= (others => '0');
            L_REG   <= (others => '0');
            tx_state  <= TX_IDLE;
            rx_state  <= RX_IDLE;
            tx_shift  <= (others => '0');
            rx_shift  <= (others => '0');
            tx_bitcnt <= 0;
            rx_bitcnt <= 0;
            -- The divider is not reset (lh5810.pdf p.77, REQ-LH5810-1012)
            SX0         <= '1';          -- SD0 high during reset
            serial_clk  <= '0';
            serial_clk_r <= '0';
            cl1_r       <= '0';
            cl0_r       <= '0';
            sd1_r       <= '1';
            p_phi_r     <= '0';
            d_out       <= (others => '0');
            d_drive     <= '0';

        elsif rising_edge(PHI_OS) then

            -- Default drive
            d_drive <= '0';

            -- Edge detection for interrupts
            cl1_r <= CL1;
            cl0_r <= to_x01(CL0_I);

            -- External-clock divider: counts CL0 rising edges when G3 = 1
            if cl0_rise = '1' then
                ext_cnt <= ext_cnt + 1;
            end if;
            sd1_r <= SD1;
            p_phi_r <= P_PHI;

            -- Interrupt flag set on rising edges
            -- The flags are set on the edge whatever the mask; the mask gates
            -- only INT (lh5810.pdf p.71; REQ-LH5810-0402, 0403, 0408).
            if (IRQ = '1') and (irq_r = '0') then
                IF_REG(0) <= '1';    -- IF0: IRQ rising edge
            end if;
            if (PB_I(7) = '1') and (pb7_r = '0') and (DDB_REG(7) = '0') then
                IF_REG(1) <= '1';    -- IF1: PB7 rising edge, input mode only
            end if;

            -- Internal clock divider. It runs on every ΦOS cycle whatever G
            -- selects, because it also gives the modulation clocks FX and FY
            -- (bits 5 to 9). It is cleared only by the RS=0100 operation.
            -- G[2:0] selects the transmit clock: 1,2,128,256,512,1024,2048,4096
            clk_div_cnt  <= clk_div_cnt + 1;
            serial_clk_r <= serial_clk;
            case G_REG(2 downto 0) is
                when "000" =>               -- ÷1
                    serial_clk <= '0';     -- main clock
                when "001" =>               -- ÷2
                    serial_clk <= not serial_clk;
                when "010" =>               -- ÷128
                    if clk_div_cnt(5 downto 0) = "111111" then serial_clk <= not serial_clk; end if;
                when "011" =>               -- ÷256
                    if clk_div_cnt(6 downto 0) = "1111111" then serial_clk <= not serial_clk; end if;
                when "100" =>               -- ÷512
                    if clk_div_cnt(7 downto 0) = x"FF" then serial_clk <= not serial_clk; end if;
                when "101" =>               -- ÷1024
                    if clk_div_cnt(8 downto 0) = "111111111" then serial_clk <= not serial_clk; end if;
                when "110" =>               -- ÷2048
                    if clk_div_cnt(9 downto 0) = "1111111111" then serial_clk <= not serial_clk; end if;
                when "111" =>               -- ÷4096
                    if clk_div_cnt(10 downto 0) = "11111111111" then serial_clk <= not serial_clk; end if;
                when others => null;
            end case;


            -- ============================================================
            -- OPC register is latched from the data bus on the falling edge of PΦ
            -- (section 3-3-2 item 8: "contents of data bus latched to OPC at the
            -- falling edge of the external input clock PΦ"). The falling edge is
            -- detected on the ΦOS rising edge that follows it.
            -- ============================================================
            if (p_phi_r = '1') and (P_PHI = '0') then
                OPC_REG <= D_I;
            end if;

            -- Register read / write
            if chip_select = '1' then

                if RW = '0' then
                    -- WRITE operations
                    case RS is
                        when "1000" =>   -- OPC register (also latched by PΦ)
                            OPC_REG <= D_I;
                        when "1001" =>   -- G register
                            G_REG   <= D_I;
                        when "1010" =>   -- MSK register
                            MSK_REG <= D_I(3 downto 0);
                        when "1011" =>   -- IF register (IF0, IF1 writeable; RD/TD read-only)
                            IF_REG(0) <= D_I(0);
                            IF_REG(1) <= D_I(1);
                            -- RD (bit2) and TD (bit3) are read-only
                        when "1100" =>   -- DDA register
                            DDA_REG <= D_I;
                        when "1101" =>   -- DDB register
                            DDB_REG <= D_I;
                        when "1110" =>   -- OPA register
                            OPA_REG <= D_I;
                        when "1111" =>   -- OPB register
                            OPB_REG <= D_I;
                        when "0111" =>   -- F register (modulation clock)
                            F_REG   <= D_I(6 downto 0);
                        when "0100" =>   -- RS=0100: reset the divider
                            clk_div_cnt <= (others => '0');
                            ext_cnt     <= (others => '0');
                            -- serial_clk is the last stage of the divider, so it is cleared too. The
                            -- cassette read of the CE-150 ROM needs it: CL0 is low after the reset.
                            serial_clk  <= '0';
                        when "0110" =>   -- RS=0110: write to L register
                            tx_shift  <= D_I;
                            IF_REG(3) <= '0';   -- reset TD
                            tx_state  <= TX_START;
                        when others =>
                            null;
                    end case;

                else
                    -- READ operations
                    d_drive <= '1';
                    case RS is
                        when "1000" =>   -- OPC register
                            d_out <= OPC_REG;
                        when "1001" =>   -- G register
                            d_out <= G_REG;
                        when "1010" =>   -- MSK register
                            -- High nibble returns CL1, SD1, PB7, IRQ (live inputs)
                            d_out <= CL1 & SD1 & PB_I(7) & IRQ & MSK_REG;
                        when "1011" =>   -- IF register
                            d_out <= "0000" & IF_REG;
                        when "1100" =>   -- DDA register
                            d_out <= DDA_REG;
                        when "1101" =>   -- DDB register
                            d_out <= DDB_REG;
                        when "1110" =>   -- OPA: read returns PA pin values
                            d_out <= PA_I;
                            -- Input bits (DDA=0): the PA pin contents are loaded into OPA
                            -- (spec 3-3-2 item 6, lh5810.pdf p.72). Output bits keep OPA.
                            for i in 0 to 7 loop
                                if DDA_REG(i) = '0' then
                                    OPA_REG(i) <= to_x01(PA_I(i));
                                end if;
                            end loop;
                        when "1111" =>   -- OPB: read returns PB pin values
                            d_out <= PB_I;
                            -- Input bits (DDB=0) are loaded into OPB, as for OPA
                            -- (lh5810.pdf p.72: OPB "has the same function as the
                            -- OPA register"; REQ-LH5810-0203).
                            for i in 0 to 7 loop
                                if DDB_REG(i) = '0' then
                                    OPB_REG(i) <= to_x01(PB_I(i));
                                end if;
                            end loop;
                        when "0111" =>   -- F register
                            d_out <= '0' & F_REG;
                        when "0101" =>   -- U register (serial receive) + reset RD
                            d_out     <= U_REG;
                            IF_REG(2) <= '0';   -- reset RD
                        when others =>
                            d_out <= (others => '0');
                    end case;
                end if;
            end if;

            -- Serial transmit state machine
            -- Triggered on rising edge of internal/external serial clock
            -- G3 = 0: from the ΦOS divider. G3 = 1: from the CL0 divider.
            if (G_REG(3) = '0' and (((serial_clk = '1') and (serial_clk_r = '0'))
                                    or (G_REG(2 downto 0) = "000")))
               or ext_tick = '1' then
                case tx_state is
                    when TX_IDLE =>
                        SX0 <= '1';
                    when TX_START =>
                        -- start bit
                        SX0 <= '0';
                        tx_state  <= TX_DATA;
                        tx_bitcnt <= 0;
                    when TX_DATA =>
                        -- shift out, LSB first
                        SX0 <= tx_shift(0);
                        tx_shift  <= '1' & tx_shift(7 downto 1);   -- shift right, fill 1
                        if tx_bitcnt = 7 then
                            tx_state <= TX_STOP1;
                        else
                            tx_bitcnt <= tx_bitcnt + 1;
                        end if;
                    when TX_STOP1 =>
                        SX0 <= '1';
                        tx_state <= TX_STOP2;
                    when TX_STOP2 =>
                        SX0 <= '1';
                        tx_state  <= TX_DONE;
                    when TX_DONE =>
                        SX0 <= '1';
                        IF_REG(3) <= '1';   -- set TD flag
                        if MSK_REG(3) = '1' then
                            -- interrupt will be generated (INT_OUT handled below)
                            null;
                        end if;
                        tx_state <= TX_IDLE;
                    when others =>
                        SX0 <= '1';
                        tx_state <= TX_IDLE;
                end case;
            end if;

            -- Serial receive (lh5810.pdf p.76-77, section 3-4-3)
            -- SD1 is read at the rising edge of CL1. Reception starts when
            -- SD1 changes from idle (1) to low, and data is read from the
            -- next clock: the first CL1 rising edge after the change falls
            -- in the start bit and is not shifted in.
            if rx_state = RX_IDLE then
                if (SD1 = '0') and (sd1_r = '1') then
                    rx_state <= RX_START;
                end if;
            elsif (CL1 = '1') and (cl1_r = '0') then
                case rx_state is
                    when RX_START =>
                        -- Clock of the start bit: enter serial data receive.
                        -- RD is reset for the period of the eight data bits.
                        rx_state  <= RX_DATA;
                        rx_bitcnt <= 0;
                        IF_REG(2) <= '0';
                    when RX_DATA =>
                        -- LSB first
                        rx_shift <= SD1 & rx_shift(7 downto 1);
                        if rx_bitcnt = 7 then
                            -- Eighth data bit: store U and set RD
                            U_REG     <= SD1 & rx_shift(7 downto 1);
                            IF_REG(2) <= '1';
                            rx_state  <= RX_IDLE;
                        else
                            rx_bitcnt <= rx_bitcnt + 1;
                        end if;
                    when others =>
                        rx_state <= RX_IDLE;
                end case;
            end if;

        end if;   -- rising_edge(PHI_OS)
    end process main_proc;

    -- ============================================================
    -- Data bus output
    -- ============================================================
    -- D_O is d_out (alias); the wrapper LH5810 drives D when D_OE = '1'.
    D_OE <= chip_select and RW;

    -- ============================================================
    -- Serial transmit clock output (CL0 pin)
    -- In internal clock mode (G3=0) and G4=1: output serial_clk
    -- ============================================================
    CL0_OE <=   '1'        when RESET = '1'                            -- low during reset
           else '0'        when G_REG(3) = '1' or G_REG(4) = '0'       -- CL0 is an input
           else '1';
    CL0_O  <=   '0'        when RESET = '1'
           else PHI_OS     when G_REG(2 downto 0) = "000"
           else serial_clk;

    -- ============================================================
    -- External transmit clock (G3 = 1), lh5810.pdf p.70. A transmit clock
    -- edge is every d-th CL0 rising edge, d = 1, 2, 128 ... 4096 from
    -- G2:G0. CL0 is sampled on ΦOS, so it must be slower than ΦOS / 2.
    -- ============================================================
    cl0_rise <= '1' when G_REG(3) = '1' and to_x01(CL0_I) = '1' and cl0_r = '0' else '0';

    ext_tick_proc: process(cl0_rise, ext_cnt, G_REG)
        variable mask : unsigned(11 downto 0);
    begin
        case G_REG(2 downto 0) is
            when "000"  => mask := to_unsigned(0, 12);      -- ÷1
            when "001"  => mask := to_unsigned(1, 12);      -- ÷2
            when "010"  => mask := to_unsigned(127, 12);    -- ÷128
            when "011"  => mask := to_unsigned(255, 12);    -- ÷256
            when "100"  => mask := to_unsigned(511, 12);    -- ÷512
            when "101"  => mask := to_unsigned(1023, 12);   -- ÷1024
            when "110"  => mask := to_unsigned(2047, 12);   -- ÷2048
            when others => mask := to_unsigned(4095, 12);   -- ÷4096
        end case;
        if cl0_rise = '1' and (ext_cnt and mask) = mask then
            ext_tick <= '1';
        else
            ext_tick <= '0';
        end if;
    end process ext_tick_proc;

    -- ============================================================
    -- Modulation clocks FX (F2:F0) and FY (F5:F3), lh5810.pdf p.72.
    -- Square waves from the free-running divider:
    --   000 = Φ/64, 001 = Φ/128, 010 = Φ/256, 011 = Φ/512, 100 = Φ/1024.
    -- Codes 101 to 111 are not defined by the PDF; they give a steady 0.
    -- ============================================================
    FX <= mod_clock(F_REG(2 downto 0), clk_div_cnt);
    FY <= mod_clock(F_REG(5 downto 3), clk_div_cnt);

    -- ============================================================
    -- Serial data output (SD0 pin), lh5810.pdf p.69 and p.72
    -- F6 = 0: normal serial data transfer, SD0 = SX0
    -- F6 = 1: modulated (audio cassette), SD0 = SX0·FX + /SX0·FY
    -- RESET clears F, so SD0 = SX0 = 1 during reset.
    -- ============================================================
    SD0 <= SX0 when F_REG(6) = '0'
           else (SX0 and FX) or ((not SX0) and FY);


    -- ============================================================
    -- Interrupt output (INT_OUT)
    -- Active-low (open-drain style – P-channel MOSFET per schematic)
    -- Asserted when any unmasked interrupt flag is set
    -- ============================================================
    INT_OUT <= '0' when (
                    RESET = '1' or                              -- low during reset
                    (IF_REG(0) = '1' and MSK_REG(0) = '1') or   -- IRQ
                    (IF_REG(1) = '1' and MSK_REG(1) = '1') or   -- PB7
                    (IF_REG(2) = '1' and MSK_REG(2) = '1') or   -- RD
                    (IF_REG(3) = '1' and MSK_REG(3) = '1')      -- TD
               ) else '1';

end architecture RTL;


-- ============================================================
-- LH5810: the chip with its real pins.
--
-- This level has only tri-state buffers. All the logic is in LH5810_core,
-- which has no tri-state: each bidirectional pin is split into _I (the pin
-- value), _O (the value to drive) and _OE ('1' = drive).
-- Synthesis for an FPGA uses LH5810_core. Simulation boards use LH5810.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LH5810 is
    port (
        PHI_OS   : in    std_logic;                     -- pin 46  ΦOS basic clock input
        RESET    : in    std_logic;                     -- pin 44  active-high, ≥3 ΦOS cycles
        PA       : inout std_logic_vector(7 downto 0);  -- pins 60,1-7
        PB       : inout std_logic_vector(7 downto 0);  -- pins 9-16
        PC       : out   std_logic_vector(7 downto 0);  -- pins 18-25  (PC0-PC7)
        P_PHI    : in    std_logic;                     -- pin 17
        CS0      : in    std_logic;                     -- pin 26  active-high
        CS1      : in    std_logic;                     -- pin 27  active-high
        nCS2     : in    std_logic;                     -- pin 28  active-low  (/CS2)
        RS       : in    std_logic_vector(3 downto 0);  -- pins 29-32  RS0-RS3
        D        : inout std_logic_vector(7 downto 0);  -- pins 52-59
        RW       : in    std_logic;                     -- pin 33  '1'=read, '0'=write
        ME0      : in    std_logic;                     -- pin 34
        ME1      : in    std_logic;                     -- pin 35
        DME0     : out   std_logic;                     -- pin 40
        DME1     : out   std_logic;                     -- pin 41
        W0       : in    std_logic;                     -- pin 36
        W1       : in    std_logic;                     -- pin 37
        WAIT_OUT : out   std_logic;                     -- pin 42
        INT_OUT  : out   std_logic;                     -- pin 43  open-drain / active-low
        IRQ      : in    std_logic;                     -- pin 45  interrupt request input
        CL0      : inout std_logic := 'Z';              -- pin 50  serial clk I/O
        SD0      : inout std_logic := 'Z';              -- pin 51  serial data I/O (SXO / SD0)
        CL1      : in    std_logic;                     -- pin 47  serial receive clock
        SD1      : in    std_logic;                     -- pin 48  serial receive input
        LC       : in    std_logic                      -- pin 49  not used
    );
end entity LH5810;

architecture RTL of LH5810 is
    signal pa_o, pa_oe, pb_o, pb_oe, d_o : std_logic_vector(7 downto 0);
    signal d_oe, cl0_o, cl0_oe, sd0_o    : std_logic;
begin

    core: entity work.LH5810_core
        port map (
            PHI_OS => PHI_OS, RESET => RESET,
            PA_I => PA, PA_O => pa_o, PA_OE => pa_oe,
            PB_I => PB, PB_O => pb_o, PB_OE => pb_oe,
            PC => PC, P_PHI => P_PHI,
            CS0 => CS0, CS1 => CS1, nCS2 => nCS2, RS => RS,
            D_I => D, D_O => d_o, D_OE => d_oe, RW => RW,
            ME0 => ME0, ME1 => ME1, DME0 => DME0, DME1 => DME1,
            W0 => W0, W1 => W1, WAIT_OUT => WAIT_OUT,
            INT_OUT => INT_OUT, IRQ => IRQ,
            CL0_I => CL0, CL0_O => cl0_o, CL0_OE => cl0_oe, SD0 => sd0_o,
            CL1 => CL1, SD1 => SD1, LC => LC);

    -- Tri-state buffers
    PA_BUF: for i in 0 to 7 generate
        PA(i) <= pa_o(i) when pa_oe(i) = '1' else 'Z';
    end generate;
    PB_BUF: for i in 0 to 7 generate
        PB(i) <= pb_o(i) when pb_oe(i) = '1' else 'Z';
    end generate;
    D   <= d_o   when d_oe   = '1' else (others => 'Z');
    CL0 <= cl0_o when cl0_oe = '1' else 'Z';
    SD0 <= sd0_o;                                   -- always driven

end architecture RTL;
