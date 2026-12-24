-- SPDX-License-Identifier: GPL-3.0-or-later
-- TRAMCTL: the control line block of the TRAMsoft Parallel/Floppy Interface. It is the CA and CB
-- half of an R65C21 that the LH5811 does not have: four control lines with edge flags, the strobe
-- and handshake outputs on CA2 and CB2, the reset delay and the printer reset.
-- Rules: TRAMsoft SPECIFICATION.md HW-6 to HW-9. The C model is sail5801/src/c/tram.c. Both give
-- the same results in test T-1 (tram5801/tests/test_t1.sh, devices/tram/tb/tb_tramctl.vhd).
--
--   9010H CRA   read: bit 7 flag CA1, bit 6 flag CA2, bits 5..0 as written
--   9011H CRB   write: bit 5 line 2 is an output. Input: bit 4 edge of line 2 (1 = positive),
--                      bit 3 shows the flag of line 2. Output: bits 4..3 with bit 5 give the
--                      mode 111 high, 110 low, 101 pulse, 100 handshake. Bit 2 stored only.
--                      Bit 1 edge of line 1 (1 = positive). Bit 0 shows the flag of line 1.
--   9012H LVL   read: bit 0..3 levels of CA1, CA2, CB1, CB2 (pin values)
--   9013H RST   read: bit 0 = the reset delay is over. write: bit 0 = 1 pulls RS0 low (RS0_LOW)
--
-- All state changes happen on the rising edge of PHI_OS (1.3 MHz). An access is seen once, on the
-- edge where its strobe goes from 0 to 1: the board must leave one cycle with no access between
-- two accesses of the same kind (the CPU does, it fetches an opcode in between).
-- No tri-state, no pull-up: a pin that TRAMCTL drives is given as value and enable.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TRAMCTL is
    generic (
        RESET_CYCLES : natural := 13000;   -- pOS cycles that RS0 and RS1 stay low after RESET (10 ms)
        RS0_CYCLES   : natural := 1300     -- length of the printer reset pulse (1 ms)
    );
    port (
        PHI_OS  : in  std_logic;
        RESET   : in  std_logic;                       -- '1' = reset
        -- register access, decoded by the board (ME1, 9010H-9013H, mirrored)
        CTL_SEL : in  std_logic;
        RS      : in  std_logic_vector(1 downto 0);
        RW      : in  std_logic;                       -- '1' = read
        DI      : in  std_logic_vector(7 downto 0);
        DO      : out std_logic_vector(7 downto 0);
        DOE     : out std_logic;
        -- accesses of the data registers of the LH5811 (level while the access runs)
        OPA_RD  : in  std_logic;
        OPA_WR  : in  std_logic;
        OPB_RD  : in  std_logic;
        OPB_WR  : in  std_logic;
        -- control line pins from outside
        CA1_I   : in  std_logic;
        CA2_I   : in  std_logic;
        CB1_I   : in  std_logic;
        CB2_I   : in  std_logic;
        -- CA2 and CB2 as outputs: value and enable (enable = line 2 is in an output mode)
        CA2_O   : out std_logic;
        CA2_OE  : out std_logic;
        CB2_O   : out std_logic;
        CB2_OE  : out std_logic;
        -- reset delay and printer reset
        HOLD    : out std_logic;                       -- '1' while RS0 and RS1 are held low after reset
        RS0_LOW : out std_logic                        -- '1' while the printer reset pulse runs
    );
end entity;

architecture rtl of TRAMCTL is
    type cr_t is array (0 to 1) of std_logic_vector(5 downto 0);
    signal cr : cr_t := (others => (others => '0'));
    signal flag : std_logic_vector(3 downto 0) := (others => '0');   -- CA1 CA2 CB1 CB2
    signal in_q : std_logic_vector(3 downto 0) := (others => '0');   -- raw inputs, last cycle
    signal out_lvl : std_logic_vector(1 downto 0) := "11";           -- CA2 CB2
    signal pulse : std_logic_vector(1 downto 0) := "00";
    signal acc_q : std_logic_vector(4 downto 0) := (others => '0');  -- OPA_RD OPA_WR OPB_RD OPB_WR CTL_WR
    signal cnt_reset : natural range 0 to RESET_CYCLES := RESET_CYCLES;
    signal cnt_rs0 : natural range 0 to RS0_CYCLES := 0;
    signal ctl_wr, rst_done : std_logic;
    signal c2_out : std_logic_vector(1 downto 0);
    signal pin : std_logic_vector(3 downto 0);
    signal vis : std_logic_vector(3 downto 0);
    signal rd_a, wr_a, rd_b, wr_b, wr_c : std_logic;       -- one-cycle access pulses
begin
    c2_out(0) <= cr(0)(5);
    c2_out(1) <= cr(1)(5);

    -- pin values: line 1 is always an input, line 2 is the output level in an output mode
    pin(0) <= CA1_I;
    pin(1) <= (out_lvl(0) and not pulse(0)) when c2_out(0) = '1' else CA2_I;
    pin(2) <= CB1_I;
    pin(3) <= (out_lvl(1) and not pulse(1)) when c2_out(1) = '1' else CB2_I;
    CA2_O <= out_lvl(0) and not pulse(0);
    CB2_O <= out_lvl(1) and not pulse(1);
    CA2_OE <= c2_out(0);
    CB2_OE <= c2_out(1);

    -- the flag as software sees it: hidden when the line is not shown (HW-7 rule 3)
    vis(0) <= flag(0) and cr(0)(0);
    vis(1) <= flag(1) and not cr(0)(5) and cr(0)(3);
    vis(2) <= flag(2) and cr(1)(0);
    vis(3) <= flag(3) and not cr(1)(5) and cr(1)(3);

    rd_a <= OPA_RD and not acc_q(0);
    wr_a <= OPA_WR and not acc_q(1);
    rd_b <= OPB_RD and not acc_q(2);
    wr_b <= OPB_WR and not acc_q(3);
    ctl_wr <= CTL_SEL and not RW;
    wr_c <= ctl_wr and not acc_q(4);

    DOE <= CTL_SEL and RW;
    rst_done <= '1' when cnt_reset = 0 else '0';
    process (RS, vis, cr, pin, rst_done)
    begin
        case RS is
            when "00"   => DO <= vis(0) & vis(1) & cr(0);
            when "01"   => DO <= vis(2) & vis(3) & cr(1);
            when "10"   => DO <= "0000" & pin(3) & pin(2) & pin(1) & pin(0);
            when others => DO <= "0000000" & rst_done;
        end case;
    end process;

    HOLD <= '1' when cnt_reset /= 0 else '0';
    RS0_LOW <= '1' when cnt_rs0 /= 0 else '0';

    process (PHI_OS)
        variable f, st : std_logic_vector(3 downto 0);
        variable clr : std_logic_vector(3 downto 0);
        variable m : std_logic_vector(2 downto 0);
        variable p : integer range 0 to 1;
    begin
        if rising_edge(PHI_OS) then
            acc_q <= ctl_wr & OPB_WR & OPB_RD & OPA_WR & OPA_RD;
            in_q <= CB2_I & CB1_I & CA2_I & CA1_I;
            if RESET = '1' then
                cr <= (others => (others => '0'));
                flag <= (others => '0');
                out_lvl <= "11";
                pulse <= "00";
                cnt_reset <= RESET_CYCLES;
                cnt_rs0 <= 0;
            else
                pulse <= "00";                                  -- a pulse lasts one cycle
                if cnt_reset /= 0 then cnt_reset <= cnt_reset - 1; end if;
                if cnt_rs0 /= 0 then cnt_rs0 <= cnt_rs0 - 1; end if;

                -- edges of the raw inputs, with the polarity that is set now
                st := (others => '0');
                if (CA1_I xor in_q(0)) = '1' and CA1_I = cr(0)(1) then st(0) := '1'; end if;
                if (CA2_I xor in_q(1)) = '1' and cr(0)(5) = '0' and CA2_I = cr(0)(4) then st(1) := '1'; end if;
                if (CB1_I xor in_q(2)) = '1' and CB1_I = cr(1)(1) then st(2) := '1'; end if;
                if (CB2_I xor in_q(3)) = '1' and cr(1)(5) = '0' and CB2_I = cr(1)(4) then st(3) := '1'; end if;

                -- a read or a write of the data register clears both flags of its port
                clr := (others => '0');
                if rd_a = '1' or wr_a = '1' then clr(1 downto 0) := "11"; end if;
                if rd_b = '1' or wr_b = '1' then clr(3 downto 2) := "11"; end if;
                f := (flag and not clr) or st;                  -- an edge in the same cycle is kept

                -- handshake ends on the active edge of line 1 (its flag is set)
                for i in 0 to 1 loop
                    if cr(i)(5 downto 3) = "100" and f(2 * i) = '1' then out_lvl(i) <= '1'; end if;
                end loop;

                -- strobe: CA2 after a read of OPA, CB2 after a write of OPB
                if rd_a = '1' then
                    if cr(0)(5 downto 3) = "101" then pulse(0) <= '1';
                    elsif cr(0)(5 downto 3) = "100" then out_lvl(0) <= '0'; end if;
                end if;
                if wr_b = '1' then
                    if cr(1)(5 downto 3) = "101" then pulse(1) <= '1';
                    elsif cr(1)(5 downto 3) = "100" then out_lvl(1) <= '0'; end if;
                end if;

                -- write of a control register or of RST
                if wr_c = '1' then
                    if RS(1) = '0' then
                        p := to_integer(unsigned(RS(0 downto 0)));
                        cr(p) <= DI(5 downto 0);
                        if DI(5) = '1' then
                            if DI(5 downto 3) = "110" then out_lvl(p) <= '0'; else out_lvl(p) <= '1'; end if;
                            pulse(p) <= '0';
                            f(2 * p + 1) := '0';
                        end if;
                    elsif RS = "11" and DI(0) = '1' then
                        cnt_rs0 <= RS0_CYCLES;
                    end if;
                end if;
                flag <= f;
            end if;
        end if;
    end process;
end architecture;
