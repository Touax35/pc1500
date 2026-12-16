-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : CDP1854A / rtl
-- File                : components/rtl/CDP1854A.vhd
-- Purpose             : Synthesisable version of components/sim/CDP1854A.vhd, the
--                       Intersil/RCA CDP1854A UART in Mode 1 (MODE pin = VDD).
-- Source              : Technical_Reference_Manuals/datasheet/CDP1854A.PDF
--
-- The behaviour is the behaviour of the simulation model (see its header):
-- Table 3 register selection, Table 1 interrupts, 16 clocks per bit, a start
-- bit checked again 8 clocks after the falling SDI edge.
--
-- Differences from the simulation model:
--   * clk is a new port. Every register changes on a rising clk edge. clk must
--     be much faster than TPB, TCLOCK and RCLOCK (100 MHz on the CE-158 board).
--   * TPB, TCLOCK, RCLOCK, PSI_n and CTS_n are inputs that clk samples. An edge
--     is seen one or two clk later than the pin edge. At the TPB trailing edge the
--     register takes TBUS as it was one clk before, so the data needs no hold time.
--   * CLEAR_n is synchronous. The board drives it from its power-on reset (the
--     simulation model starts cleared at time 0).
--   * The bus is split: RBUS is always driven, RBUS_OE = '1' when the chip drives
--     the pins (selected and RD/WR = 1).
--   * MON_CR is the control register. It is not a pin: the PTY bridge of the
--     simulation reads the framing from it.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity CDP1854A is
    port (
        clk     : in  std_logic;
        CLEAR_n : in  std_logic;                     -- pin 21
        CS1     : in  std_logic;                     -- pin 23
        CS2_n   : in  std_logic;                     -- pin 4
        CS3     : in  std_logic;                     -- pin 35
        RD_WR   : in  std_logic;                     -- pin 34
        RSEL    : in  std_logic;                     -- pin 16
        TPB     : in  std_logic;                     -- pin 18
        TBUS    : in  std_logic_vector(7 downto 0);  -- pins 26-33
        RBUS    : out std_logic_vector(7 downto 0);  -- pins 5-12
        RBUS_OE : out std_logic;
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
        PE_OE   : out std_logic;                     -- pin 15
        MON_CR  : out std_logic_vector(7 downto 0)   -- control register (not a pin)
    );
end entity CDP1854A;

architecture rtl of CDP1854A is

    -- control register bits (Table 4)
    constant C_TR : natural := 7;  constant C_BRK : natural := 6;  constant C_IE  : natural := 5;
    constant C_WLS2 : natural := 4; constant C_WLS1 : natural := 3; constant C_SBS : natural := 2;
    constant C_EPE : natural := 1; constant C_PI : natural := 0;

    type rx_state_t is (RX_IDLE, RX_ARMED, RX_START, RX_BITS);

    signal cr                       : std_logic_vector(7 downto 0) := (others => '0');
    signal rhr                      : std_logic_vector(7 downto 0) := (others => '0');
    signal st_thre, st_tsre         : std_logic := '1';
    signal st_psi, st_fe, st_pe     : std_logic := '0';
    signal st_oe, st_da             : std_logic := '0';
    signal i_thre, i_done, i_cts    : std_logic := '0';
    signal sdo_i                    : std_logic := '1';
    signal sel                      : std_logic;

    -- input samples: (0) = this clk, (1) = the clk before
    signal tpb_s, tclk_s, rclk_s, psi_s, cts_s : std_logic_vector(1 downto 0) := "00";
    signal sdi_s                    : std_logic := '1';
    signal tbus_d                   : std_logic_vector(7 downto 0) := (others => '0');

    -- CPU side: register selection latched at the TPB leading edge
    signal acc_rd, acc_rsel, acc_sel : std_logic := '0';
    -- transmitter
    signal thr      : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_busy  : std_logic := '0';
    signal tx_frame : std_logic_vector(0 to 11) := (others => '1');
    signal tx_len   : natural range 0 to 12 := 0;
    signal tx_bit   : natural range 0 to 12 := 0;
    signal tx_cnt   : natural range 0 to 32 := 0;
    signal tx_stopc : natural range 0 to 32 := 16;
    -- receiver
    signal rx_state : rx_state_t := RX_IDLE;
    signal rx_cnt   : natural range 0 to 16 := 0;
    signal rx_bit   : natural range 0 to 10 := 0;
    signal rx_sh    : std_logic_vector(9 downto 0) := (others => '0');
    signal rx_n     : natural range 0 to 9 := 0;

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
        for i in d'low to d'high loop
            if i - d'low < n then p := p xor d(i); end if;
        end loop;
        if even = '1' then return p; else return not p; end if;  -- even: total ones even
    end function;

begin

    sel <= CS1 and not CS2_n and CS3;

    main : process (clk)
        variable tpb_rise, tpb_fall, tclk_fall, rclk_fall : boolean;
        variable wl        : natural range 5 to 8;
        variable just_done : boolean;
        variable busy      : std_logic;
        variable bitn      : natural range 0 to 12;
        variable frame     : std_logic_vector(0 to 11);
        variable len       : natural range 0 to 12;
    begin
        if rising_edge(clk) then
            tpb_s  <= tpb_s(0)  & TPB;
            tclk_s <= tclk_s(0) & TCLOCK;
            rclk_s <= rclk_s(0) & RCLOCK;
            psi_s  <= psi_s(0)  & PSI_n;
            cts_s  <= cts_s(0)  & CTS_n;
            sdi_s  <= SDI;
            tbus_d <= TBUS;
            tpb_rise  := tpb_s = "01";
            tpb_fall  := tpb_s = "10";
            tclk_fall := tclk_s = "10";
            rclk_fall := rclk_s = "10";

            if CLEAR_n = '0' then
                cr <= (others => '0');  rhr <= (others => '0');
                st_thre <= '1'; st_tsre <= '1'; st_psi <= '0'; st_fe <= '0';
                st_pe <= '0'; st_oe <= '0'; st_da <= '0';
                i_thre <= '0'; i_done <= '0'; i_cts <= '0';
                sdo_i <= '1';  tx_busy <= '0';  rx_state <= RX_IDLE;
                acc_sel <= '0';
            else
                ------------------------------------------------------------------
                -- CPU interface
                ------------------------------------------------------------------
                if tpb_rise then
                    acc_sel <= sel;  acc_rd <= RD_WR;  acc_rsel <= RSEL;
                    if sel = '1' then
                        if RD_WR = '1' and RSEL = '0' then             -- read data
                            st_da <= '0';
                        elsif RD_WR = '1' and RSEL = '1' then          -- read status
                            i_thre <= '0';  i_done <= '0';  i_cts <= '0';
                        elsif RSEL = '0' then                          -- write character
                            i_thre <= '0';  i_done <= '0';
                        end if;
                    end if;
                end if;
                if tpb_fall and acc_sel = '1' then
                    if acc_rd = '0' and acc_rsel = '0' then            -- load THR
                        thr <= tbus_d;
                        st_thre <= '0';
                    elsif acc_rd = '0' and acc_rsel = '1' then         -- load control
                        if tbus_d(7) = '1' then
                            cr(C_TR) <= '1';
                        else
                            cr <= tbus_d;
                        end if;
                    elsif acc_rd = '1' and acc_rsel = '1' then         -- status read done
                        st_psi <= '0';
                    end if;
                end if;

                ------------------------------------------------------------------
                -- Peripheral status inputs
                ------------------------------------------------------------------
                if psi_s = "10" then st_psi <= '1'; end if;
                if cts_s = "01" and st_thre = '1' and st_tsre = '1' then i_cts <= '1'; end if;

                ------------------------------------------------------------------
                -- Transmitter
                ------------------------------------------------------------------
                if tclk_fall then
                    just_done := false;
                    busy := tx_busy;
                    bitn := tx_bit;
                    if busy = '1' then
                        if (tx_bit = tx_len - 1 and tx_cnt + 1 = tx_stopc) or
                           (tx_bit < tx_len - 1 and tx_cnt + 1 = 16) then
                            tx_cnt <= 0;
                            bitn := tx_bit + 1;
                            tx_bit <= bitn;
                            if bitn = tx_len then
                                busy := '0';
                                just_done := true;
                                sdo_i <= '1';
                            else
                                sdo_i <= tx_frame(bitn);
                            end if;
                        else
                            tx_cnt <= tx_cnt + 1;
                        end if;
                    end if;
                    if busy = '0' then
                        if st_thre = '0' and cts_s(0) = '0' then
                            -- load the transmitter shift register from THR
                            wl := word_len(cr);
                            frame := (others => '1');
                            frame(0) := '0';
                            for i in 0 to 7 loop
                                if i < wl then frame(1 + i) := thr(i); end if;
                            end loop;
                            len := 1 + wl;
                            if cr(C_PI) = '0' then
                                frame(len) := parity(thr, wl, cr(C_EPE));
                                len := len + 1;
                            end if;
                            frame(len) := '1';                        -- stop bit(s), one long slot
                            tx_frame <= frame;
                            tx_len   <= len + 1;
                            tx_stopc <= stop_clocks(cr);
                            tx_bit <= 0;  tx_cnt <= 0;  busy := '1';
                            st_thre <= '1';  st_tsre <= '0';
                            if cr(C_TR) = '1' then i_thre <= '1'; end if;
                            sdo_i <= '0';                             -- start bit
                        elsif just_done then                          -- THRE.TSRE
                            st_tsre <= '1';
                            i_done  <= '1';
                        end if;
                    end if;
                    tx_busy <= busy;
                end if;

                ------------------------------------------------------------------
                -- Receiver
                ------------------------------------------------------------------
                if rclk_fall then
                    case rx_state is
                        when RX_IDLE =>                       -- wait for a mark first
                            if sdi_s = '1' then rx_state <= RX_ARMED; end if;
                        when RX_ARMED =>
                            if sdi_s = '0' then rx_state <= RX_START; rx_cnt <= 1; end if;
                        when RX_START =>
                            if rx_cnt + 1 = 8 then
                                if sdi_s = '0' then
                                    rx_state <= RX_BITS;  rx_cnt <= 0;  rx_bit <= 0;
                                    if cr(C_PI) = '0' then
                                        rx_n <= word_len(cr) + 1;
                                    else
                                        rx_n <= word_len(cr);
                                    end if;
                                else
                                    rx_state <= RX_ARMED;              -- false start bit
                                end if;
                            else
                                rx_cnt <= rx_cnt + 1;
                            end if;
                        when RX_BITS =>
                            if rx_cnt + 1 = 16 then
                                rx_cnt <= 0;
                                if rx_bit < rx_n then
                                    rx_sh(rx_bit) <= sdi_s;
                                    rx_bit <= rx_bit + 1;
                                else                                   -- first stop bit
                                    wl := word_len(cr);
                                    for i in 0 to 7 loop
                                        if i < wl then rhr(i) <= rx_sh(i); else rhr(i) <= '0'; end if;
                                    end loop;
                                    st_oe <= st_da;
                                    if cr(C_PI) = '0' and rx_sh(wl) /= parity(rx_sh, wl, cr(C_EPE)) then
                                        st_pe <= '1';
                                    else
                                        st_pe <= '0';
                                    end if;
                                    st_fe <= not sdi_s;
                                    st_da <= '1';
                                    rx_state <= RX_IDLE;
                                end if;
                            else
                                rx_cnt <= rx_cnt + 1;
                            end if;
                    end case;
                end if;
            end if;
        end if;
    end process main;

    -- Outputs
    SDO    <= '0' when cr(C_BRK) = '1' else sdo_i;
    RTS_n  <= '0' when cr(C_TR) = '1' or st_thre = '0' or st_tsre = '0' else '1';
    DA_n   <= not st_da;
    THRE_n <= not st_thre;
    FE     <= st_fe;
    PE_OE  <= st_pe or st_oe;
    INT_n  <= '0' when cr(C_IE) = '1' and
                   (st_da = '1' or i_thre = '1' or i_done = '1' or st_psi = '1' or i_cts = '1')
              else '1';
    MON_CR <= cr;

    RBUS    <= rhr when RSEL = '0' else
               st_thre & st_tsre & st_psi & (not ES_n) & st_fe & st_pe & st_oe & st_da;
    RBUS_OE <= sel and RD_WR;

end architecture rtl;
