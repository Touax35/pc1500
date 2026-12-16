-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : CDP1854A / sim
-- File                : components/sim/CDP1854A.vhd
-- Purpose             : SIMULATION MODEL of the Intersil/RCA CDP1854A UART,
--                       Mode 1 (MODE pin = VDD, CDP1800-series interface).
-- Source              : Technical_Reference_Manuals/datasheet/CDP1854A.PDF
--                       (pinout p.2, functions p.6-7, Tables 1-4, Figures 3-5)
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- CPU interface (Table 3): selected when CS1 = 1, CS2_n = 0 and CS3 = 1.
--   RSEL RD/WR
--    0    0   load Transmitter Holding Register (THR) on the trailing edge of TPB
--    0    1   read Receiver Holding Register (RHR); DA is reset at the TPB leading edge
--    1    0   load Control Register on the trailing edge of TPB. A byte with
--             bit 7 (TR) = 1 sets TR only and leaves the other bits as they were.
--    1    1   read Status Register
--   The bus drivers are on whenever the chip is selected and RD/WR = 1.
-- Transmitter: clocked on the falling edges of TCLOCK (16 clocks per bit).
--   The Transmitter Shift Register is loaded when THR is full and CTS_n = 0.
--   THRE is set at the same clock (the datasheet sets it one clock later).
--   Frame: start bit, 5-8 data bits LSB first, parity unless PI, 1 / 1.5 / 2 stop.
--   BREAK holds SDO low.
-- Receiver: clocked on the falling edges of RCLOCK. A falling SDI is checked again
--   8 clocks later (7.5 in the datasheet); then every bit is sampled 16 clocks
--   apart. At the first stop bit the character goes to RHR, OE = old DA,
--   PE and FE are updated and DA is set.
-- Interrupts (Table 1), when IE = 1: DA; THRE (only if TR); THRE.TSRE; PSI
--   falling edge; CTS rising edge when THRE.TSRE. Reset as in Table 1.
-- Model choices (not in the datasheet):
--   * At time 0 and while CLEAR_n = 0 the chip is cleared. THRE and TSRE are set
--     after a clear (the transmitter is empty); the other status bits are 0.
--   * The ES status bit follows ES_n (low = set) level by level.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity CDP1854A is
    generic (TPD : time := 100 ns);
    port (
        CLEAR_n : in  std_logic;                     -- pin 21
        CS1     : in  std_logic;                     -- pin 23
        CS2_n   : in  std_logic;                     -- pin 4
        CS3     : in  std_logic;                     -- pin 35
        RD_WR   : in  std_logic;                     -- pin 34 (MRD on the CE-158 drawing)
        RSEL    : in  std_logic;                     -- pin 16
        TPB     : in  std_logic;                     -- pin 18
        TBUS    : in  std_logic_vector(7 downto 0);  -- pins 26-33 (T BUS 7..0)
        RBUS    : out std_logic_vector(7 downto 0);  -- pins 5-12  (R BUS 7..0)
        TCLOCK  : in  std_logic;                     -- pin 40
        RCLOCK  : in  std_logic;                     -- pin 17
        SDI     : in  std_logic;                     -- pin 20
        SDO     : out std_logic;                     -- pin 25
        CTS_n   : in  std_logic;                     -- pin 39
        ES_n    : in  std_logic;                     -- pin 38
        PSI_n   : in  std_logic;                     -- pin 37
        RTS_n   : out std_logic;                     -- pin 24
        INT_n   : out std_logic;                     -- pin 13
        DA_n    : out std_logic;                     -- pin 19
        THRE_n  : out std_logic;                     -- pin 22
        FE      : out std_logic;                     -- pin 14
        PE_OE   : out std_logic                      -- pin 15
    );
end entity CDP1854A;

architecture sim of CDP1854A is

    -- control register bits (Table 4)
    constant C_TR : natural := 7;  constant C_BRK : natural := 6;  constant C_IE  : natural := 5;
    constant C_WLS2 : natural := 4; constant C_WLS1 : natural := 3; constant C_SBS : natural := 2;
    constant C_EPE : natural := 1; constant C_PI : natural := 0;

    signal cr                       : std_logic_vector(7 downto 0) := (others => '0');
    signal rhr                      : std_logic_vector(7 downto 0) := (others => '0');
    signal st_thre, st_tsre         : std_logic := '1';
    signal st_psi, st_fe, st_pe     : std_logic := '0';
    signal st_oe, st_da             : std_logic := '0';
    signal i_thre, i_done, i_cts    : std_logic := '0';   -- latched interrupt causes
    signal sdo_i                    : std_logic := '1';
    signal sel                      : std_logic;

    function word_len (c : std_logic_vector(7 downto 0)) return natural is
    begin
        if    c(C_WLS2) = '0' and c(C_WLS1) = '0' then return 5;
        elsif c(C_WLS2) = '0' and c(C_WLS1) = '1' then return 6;
        elsif c(C_WLS2) = '1' and c(C_WLS1) = '0' then return 7;
        else return 8; end if;
    end function;

    -- stop length in TCLOCK periods (16 per bit)
    function stop_clocks (c : std_logic_vector(7 downto 0)) return natural is
    begin
        if c(C_SBS) = '0' then return 16;
        elsif word_len(c) = 5 then return 24;          -- 1.5 stop bits
        else return 32; end if;
    end function;

    function parity (d : std_logic_vector; n : natural; even : std_logic) return std_logic is
        variable p : std_logic := '0';
    begin
        for i in 0 to n - 1 loop p := p xor d(i); end loop;
        if even = '1' then return p; else return not p; end if;  -- even: total ones even
    end function;

begin

    sel <= To_X01(CS1) and not To_X01(CS2_n) and To_X01(CS3);

    main : process (CLEAR_n, TPB, TCLOCK, RCLOCK, PSI_n, CTS_n)
        -- CPU side: register selection latched at the TPB leading edge
        variable acc_rd, acc_rsel, acc_sel : std_logic := '0';
        -- transmitter
        variable tx_busy  : boolean := false;
        variable tx_frame : std_logic_vector(0 to 11);        -- start, data, parity, stop
        variable tx_len   : natural := 0;                     -- bits in tx_frame
        variable tx_bit   : natural := 0;
        variable tx_cnt   : natural := 0;
        variable tx_stopc : natural := 16;
        variable thr      : std_logic_vector(7 downto 0) := (others => '0');
        -- receiver
        type rx_state_t is (RX_IDLE, RX_ARMED, RX_START, RX_BITS);
        variable rx_state : rx_state_t := RX_IDLE;
        variable rx_cnt   : natural := 0;
        variable rx_bit   : natural := 0;
        variable rx_sh    : std_logic_vector(9 downto 0) := (others => '0');
        variable rx_n     : natural := 0;                     -- data + parity bits expected
        variable wl       : natural;
        variable just_done : boolean;

        procedure load_tsr is
        begin
            wl := word_len(cr);
            tx_frame := (others => '1');
            tx_frame(0) := '0';
            for i in 0 to wl - 1 loop tx_frame(1 + i) := thr(i); end loop;
            tx_len := 1 + wl;
            if cr(C_PI) = '0' then
                tx_frame(tx_len) := parity(thr, wl, cr(C_EPE));
                tx_len := tx_len + 1;
            end if;
            tx_frame(tx_len) := '1';                        -- stop bit(s), one long slot
            tx_len := tx_len + 1;
            tx_stopc := stop_clocks(cr);
            tx_bit := 0;  tx_cnt := 0;  tx_busy := true;
            st_thre <= '1';  st_tsre <= '0';
            if cr(C_TR) = '1' then i_thre <= '1'; end if;   -- THRE interrupt needs TR
        end procedure;

    begin
        if CLEAR_n = '0' then
            cr <= (others => '0');  rhr <= (others => '0');
            st_thre <= '1'; st_tsre <= '1'; st_psi <= '0'; st_fe <= '0';
            st_pe <= '0'; st_oe <= '0'; st_da <= '0';
            i_thre <= '0'; i_done <= '0'; i_cts <= '0';
            sdo_i <= '1';  tx_busy := false;  rx_state := RX_IDLE;
        else
            ------------------------------------------------------------------
            -- CPU interface
            ------------------------------------------------------------------
            if rising_edge(TPB) then
                acc_sel := sel;  acc_rd := To_X01(RD_WR);  acc_rsel := To_X01(RSEL);
                if acc_sel = '1' then
                    if acc_rd = '1' and acc_rsel = '0' then            -- read data
                        st_da <= '0';
                    elsif acc_rd = '1' and acc_rsel = '1' then         -- read status
                        i_thre <= '0';  i_done <= '0';  i_cts <= '0';
                    elsif acc_rsel = '0' then                          -- write character
                        i_thre <= '0';  i_done <= '0';
                    end if;
                end if;
            end if;
            if falling_edge(TPB) and acc_sel = '1' then
                if acc_rd = '0' and acc_rsel = '0' then                -- load THR
                    thr := To_01(TBUS);
                    st_thre <= '0';
                elsif acc_rd = '0' and acc_rsel = '1' then             -- load control
                    if TBUS(7) = '1' then
                        cr(C_TR) <= '1';
                    else
                        cr <= To_01(TBUS);
                    end if;
                elsif acc_rd = '1' and acc_rsel = '1' then             -- status read done
                    st_psi <= '0';
                end if;
            end if;

            ------------------------------------------------------------------
            -- Peripheral status inputs
            ------------------------------------------------------------------
            if falling_edge(PSI_n) then st_psi <= '1'; end if;
            if rising_edge(CTS_n) and st_thre = '1' and st_tsre = '1' then i_cts <= '1'; end if;

            ------------------------------------------------------------------
            -- Transmitter
            ------------------------------------------------------------------
            if falling_edge(TCLOCK) then
                just_done := false;
                if tx_busy then
                    tx_cnt := tx_cnt + 1;
                    if (tx_bit = tx_len - 1 and tx_cnt = tx_stopc) or
                       (tx_bit < tx_len - 1 and tx_cnt = 16) then
                        tx_cnt := 0;
                        tx_bit := tx_bit + 1;
                        if tx_bit = tx_len then
                            tx_busy := false;
                            just_done := true;
                            sdo_i <= '1';
                        else
                            sdo_i <= tx_frame(tx_bit);
                        end if;
                    end if;
                end if;
                if not tx_busy then
                    if st_thre = '0' and To_X01(CTS_n) = '0' then
                        load_tsr;
                        sdo_i <= '0';                                   -- start bit
                    elsif just_done then                                -- THRE.TSRE
                        st_tsre <= '1';
                        i_done  <= '1';
                    end if;
                end if;
            end if;

            ------------------------------------------------------------------
            -- Receiver
            ------------------------------------------------------------------
            if falling_edge(RCLOCK) then
                case rx_state is
                    when RX_IDLE =>                       -- wait for a mark first
                        if To_X01(SDI) = '1' then rx_state := RX_ARMED; end if;
                    when RX_ARMED =>
                        if To_X01(SDI) = '0' then rx_state := RX_START; rx_cnt := 1; end if;
                    when RX_START =>
                        rx_cnt := rx_cnt + 1;
                        if rx_cnt = 8 then
                            if To_X01(SDI) = '0' then
                                rx_state := RX_BITS;  rx_cnt := 0;  rx_bit := 0;
                                rx_n := word_len(cr);
                                if cr(C_PI) = '0' then rx_n := rx_n + 1; end if;
                            else
                                rx_state := RX_ARMED;                  -- false start bit
                            end if;
                        end if;
                    when RX_BITS =>
                        rx_cnt := rx_cnt + 1;
                        if rx_cnt = 16 then
                            rx_cnt := 0;
                            if rx_bit < rx_n then
                                rx_sh(rx_bit) := To_X01(SDI);
                                rx_bit := rx_bit + 1;
                            else                                       -- first stop bit
                                wl := word_len(cr);
                                rhr <= (others => '0');
                                for i in 0 to 7 loop
                                    if i < wl then rhr(i) <= rx_sh(i); end if;
                                end loop;
                                st_oe <= st_da;
                                if cr(C_PI) = '0' and rx_sh(wl) /= parity(rx_sh, wl, cr(C_EPE)) then
                                    st_pe <= '1';
                                else
                                    st_pe <= '0';
                                end if;
                                st_fe <= not To_X01(SDI);
                                st_da <= '1';
                                rx_state := RX_IDLE;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process main;

    -- Outputs
    SDO    <= '0' after TPD when cr(C_BRK) = '1' else sdo_i after TPD;
    RTS_n  <= '0' after TPD when cr(C_TR) = '1' or st_thre = '0' or st_tsre = '0' else '1' after TPD;
    DA_n   <= not st_da after TPD;
    THRE_n <= not st_thre after TPD;
    FE     <= st_fe after TPD;
    PE_OE  <= (st_pe or st_oe) after TPD;
    INT_n  <= '0' after TPD when cr(C_IE) = '1' and
                   (st_da = '1' or i_thre = '1' or i_done = '1' or st_psi = '1' or i_cts = '1')
              else '1' after TPD;

    RBUS <= rhr after TPD when sel = '1' and To_X01(RD_WR) = '1' and To_X01(RSEL) = '0' else
            (st_thre & st_tsre & st_psi & (not To_X01(ES_n)) & st_fe & st_pe & st_oe & st_da) after TPD
                                when sel = '1' and To_X01(RD_WR) = '1' and To_X01(RSEL) = '1' else
            (others => 'Z') after TPD;

end architecture sim;
