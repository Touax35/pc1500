-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entities            : R65C21_core (all the logic), R65C21 (the chip with its pins)
-- File                : components/rtl/R65C21.vhd
-- Purpose             : Synthesisable Rockwell R65C21 Peripheral Interface Adapter (PIA):
--                       two 8-bit ports, four interrupt and handshake lines, two interrupt
--                       outputs. It is also an R6520 and an MC6821 (p. 1-19).
-- Source              : components/doc/R65C21.pdf (Rockwell document 29651N53, rev. 5,
--                       June 1987). "p." in the comments is a page of it.
-- Note                : components/doc/R65C21.md (rules, and the choices where the data
--                       sheet contradicts itself)
-- Test                : tools/r65c21_rtl.sh
--
-- clk is not a pin of the chip. Every register changes on a rising clk edge. clk must be
-- at least 8 times faster than PHI2, which is sampled like every other input. An event at
-- a PHI2 edge or at a pin edge is seen at the outputs two or three clk later.
--
-- At the end of a cycle (PHI2 falls) the registers take the bus as it was one clk before
-- the edge: the bus needs no hold time.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity R65C21_core is
    port (
        clk     : in  std_logic;                     -- not a pin
        RES_n   : in  std_logic;
        PHI2    : in  std_logic;
        CS0     : in  std_logic;
        CS1     : in  std_logic;
        CS2_n   : in  std_logic;
        RW      : in  std_logic;                     -- '1' = read
        RS      : in  std_logic_vector(1 downto 0);
        D_I     : in  std_logic_vector(7 downto 0);
        D_O     : out std_logic_vector(7 downto 0);
        D_OE    : out std_logic;
        IRQA_OE : out std_logic;                     -- '1' = pull IRQA low
        IRQB_OE : out std_logic;                     -- '1' = pull IRQB low
        -- For a bidirectional pin: _I is the level of the pin, also when the chip drives it,
        -- _O the level to drive, and _OE = '1' drives it.
        PA_I    : in  std_logic_vector(7 downto 0);
        PA_O    : out std_logic_vector(7 downto 0);
        PA_OE   : out std_logic_vector(7 downto 0);
        CA1     : in  std_logic;
        CA2_I   : in  std_logic;
        CA2_O   : out std_logic;
        CA2_OE  : out std_logic;
        PB_I    : in  std_logic_vector(7 downto 0);
        PB_O    : out std_logic_vector(7 downto 0);
        PB_OE   : out std_logic_vector(7 downto 0);
        CB1     : in  std_logic;
        CB2_I   : in  std_logic;
        CB2_O   : out std_logic;
        CB2_OE  : out std_logic
    );
end entity R65C21_core;

architecture rtl of R65C21_core is
    -- Inputs, sampled: index 1 is the newest value that may be used, 2 is one clk older
    type byte3_t is array (0 to 2) of std_logic_vector(7 downto 0);
    type rs3_t   is array (0 to 2) of std_logic_vector(1 downto 0);
    signal res_s, phi2_s, sel_s, rw_s : std_logic_vector(0 to 2) := (others => '0');
    signal rs_s                       : rs3_t := (others => (others => '0'));
    signal di_s                       : byte3_t := (others => (others => '0'));
    signal pa_s, pb_s                 : byte3_t := (others => (others => '1'));

    -- Everything that the chip has twice: index 0 is side A, 1 is side B
    type line3_t is array (0 to 1) of std_logic_vector(0 to 2);
    type byte2_t is array (0 to 1) of std_logic_vector(7 downto 0);
    type ctrl_t  is array (0 to 1) of std_logic_vector(5 downto 0);
    signal c1_s, c2_s   : line3_t := (others => (others => '1'));       -- CA1, CB1 and CA2, CB2
    signal outr, ddr    : byte2_t := (others => (others => '0'));       -- ORA, ORB and DDRA, DDRB
    signal cr           : ctrl_t  := (others => (others => '0'));       -- bits 5 to 0 of CRA, CRB
    signal irq1, irq2   : std_logic_vector(0 to 1) := "00";             -- bits 7 and 6 of CRA, CRB
    signal strobe_n     : std_logic_vector(0 to 1) := "11";             -- CA2, CB2 in the modes 100 and 101
    signal b_written    : std_logic := '0';                             -- CB2 falls at the next rise of PHI2
begin

    process (clk)
        variable rise, fall, access_data : boolean;
        variable side                    : natural range 0 to 1;
    begin
        if rising_edge(clk) then
            res_s   <= RES_n & res_s(0 to 1);
            phi2_s  <= PHI2 & phi2_s(0 to 1);
            sel_s   <= (CS0 and CS1 and not CS2_n) & sel_s(0 to 1);
            rw_s    <= RW & rw_s(0 to 1);
            rs_s    <= RS & rs_s(0 to 1);
            di_s    <= D_I & di_s(0 to 1);
            pa_s    <= PA_I & pa_s(0 to 1);
            pb_s    <= PB_I & pb_s(0 to 1);
            c1_s(0) <= CA1 & c1_s(0)(0 to 1);
            c1_s(1) <= CB1 & c1_s(1)(0 to 1);
            c2_s(0) <= CA2_I & c2_s(0)(0 to 1);
            c2_s(1) <= CB2_I & c2_s(1)(0 to 1);

            rise := phi2_s(1) = '1' and phi2_s(2) = '0';
            fall := phi2_s(1) = '0' and phi2_s(2) = '1';
            side := to_integer(unsigned(rs_s(2)(1 downto 1)));
            access_data := fall and sel_s(2) = '1' and rs_s(2)(0) = '0' and cr(side)(2) = '1';

            ------------------------------------------------------------ strobes (p. 1-26, 1-27)
            -- Side A: CA2 falls when the read of ORA ends, and a pulse ends at the next fall of PHI2.
            -- Side B: CB2 falls at the first rise of PHI2 after the write of ORB, and a pulse
            -- ends at the next rise.
            if fall and cr(0)(3) = '1' then strobe_n(0) <= '1'; end if;
            if rise then
                if cr(1)(3) = '1' then strobe_n(1) <= '1'; end if;
                if b_written = '1' then strobe_n(1) <= '0'; end if;
                b_written <= '0';
            end if;

            ------------------------------------------------------------ end of a bus cycle (p. 1-21)
            if fall and sel_s(2) = '1' and rw_s(2) = '0' then
                if rs_s(2)(0) = '1' then
                    cr(side) <= di_s(2)(5 downto 0);     -- bits 7 and 6 are read-only
                    if di_s(2)(5 downto 4) /= "10" then  -- leaves the strobe modes
                        strobe_n(side) <= '1';
                        if side = 1 then b_written <= '0'; end if;
                    end if;
                elsif cr(side)(2) = '1' then
                    outr(side) <= di_s(2);
                else
                    ddr(side) <= di_s(2);
                end if;
            end if;
            if access_data then
                if rw_s(2) = '1' then                    -- a read clears both flags of the side (p. 1-21)
                    irq1(side) <= '0';
                    irq2(side) <= '0';
                    if side = 0 and cr(0)(5 downto 4) = "10" then
                        strobe_n(0) <= '0';
                    end if;
                elsif side = 1 and cr(1)(5 downto 4) = "10" then
                    b_written <= '1';
                end if;
            end if;

            ------------------------------------------------------------ CA1, CA2, CB1, CB2 (p. 1-24, 1-25)
            -- After the bus: an edge at the moment of a read is not lost
            for s in 0 to 1 loop
                if c1_s(s)(1) /= c1_s(s)(2) and c1_s(s)(1) = cr(s)(1) then
                    irq1(s) <= '1';
                    if cr(s)(5 downto 3) = "100" then strobe_n(s) <= '1'; end if;    -- handshake: restored
                end if;
                if cr(s)(5) = '1' then
                    irq2(s) <= '0';                      -- an output: always 0
                elsif c2_s(s)(1) /= c2_s(s)(2) and c2_s(s)(1) = cr(s)(4) then
                    irq2(s) <= '1';
                end if;
            end loop;

            ------------------------------------------------------------ reset (p. 1-20)
            if res_s(1) = '0' then
                outr <= (others => (others => '0'));
                ddr  <= (others => (others => '0'));
                cr   <= (others => (others => '0'));
                irq1 <= "00"; irq2 <= "00";
                strobe_n <= "11"; b_written <= '0';
            end if;
        end if;
    end process;

    ------------------------------------------------------------ reading (p. 1-21, 1-26)
    D_OE <= PHI2 and CS0 and CS1 and not CS2_n and RW;
    process (all)
    begin
        case RS is
            when "00" =>
                if cr(0)(2) = '1' then D_O <= pa_s(1);   -- the pins, also of output lines
                else                   D_O <= ddr(0); end if;
            when "01" =>
                D_O <= irq1(0) & irq2(0) & cr(0);
            when "10" =>
                if cr(1)(2) = '1' then D_O <= (outr(1) and ddr(1)) or (pb_s(1) and not ddr(1));
                else                   D_O <= ddr(1); end if;
            when others =>
                D_O <= irq1(1) & irq2(1) & cr(1);
        end case;
    end process;

    ------------------------------------------------------------ interrupts (p. 1-21, table 2)
    -- In an output mode of CA2, bit 3 is not an enable, but the flag is 0
    IRQA_OE <= (irq1(0) and cr(0)(0)) or (irq2(0) and cr(0)(3));
    IRQB_OE <= (irq1(1) and cr(1)(0)) or (irq2(1) and cr(1)(3));

    ------------------------------------------------------------ pins
    PA_O   <= outr(0);
    PA_OE  <= ddr(0);
    PB_O   <= outr(1);
    PB_OE  <= ddr(1);
    CA2_OE <= cr(0)(5);
    CA2_O  <= cr(0)(3) when cr(0)(4) = '1' else strobe_n(0);
    CB2_OE <= cr(1)(5);
    CB2_O  <= cr(1)(3) when cr(1)(4) = '1' else strobe_n(1);

end architecture rtl;


-- ============================================================
-- R65C21: the chip with its pins (the numbers are those of the 40-pin DIP, p. 1-19), and clk.
-- This level has only tri-state buffers. Use R65C21_core inside an FPGA.
-- PA and CA2 have pull-ups in the chip (p. 1-23): the board must add them.
-- ============================================================
library ieee;
use ieee.std_logic_1164.all;

entity R65C21 is
    port (
        clk    : in    std_logic;                     -- not a pin
        PA     : inout std_logic_vector(7 downto 0);  -- pins 2-9
        PB     : inout std_logic_vector(7 downto 0);  -- pins 10-17
        CB1    : in    std_logic;                     -- pin 18
        CB2    : inout std_logic;                     -- pin 19
        RW     : in    std_logic;                     -- pin 21, '1' = read
        CS0    : in    std_logic;                     -- pin 22
        CS2_n  : in    std_logic;                     -- pin 23
        CS1    : in    std_logic;                     -- pin 24
        PHI2   : in    std_logic;                     -- pin 25
        D      : inout std_logic_vector(7 downto 0);  -- pins 33-26 (D0 is 33)
        RES_n  : in    std_logic;                     -- pin 34
        RS     : in    std_logic_vector(1 downto 0);  -- pins 35, 36 (RS0 is 36)
        IRQB_n : out   std_logic;                     -- pin 37, open drain
        IRQA_n : out   std_logic;                     -- pin 38, open drain
        CA2    : inout std_logic;                     -- pin 39
        CA1    : in    std_logic                      -- pin 40
    );
end entity R65C21;

architecture rtl of R65C21 is
    signal pa_i, pa_o, pa_oe, pb_i, pb_o, pb_oe, d_i, d_o : std_logic_vector(7 downto 0);
    signal d_oe, irqa_oe, irqb_oe                         : std_logic;
    signal ca1_i, ca2_i, ca2_o, ca2_oe                    : std_logic;
    signal cb1_i, cb2_i, cb2_o, cb2_oe                    : std_logic;
begin
    -- a pull-up gives 'H' in a simulation: the core compares with '1'
    d_i   <= to_x01(D);
    pa_i  <= to_x01(PA);
    pb_i  <= to_x01(PB);
    ca1_i <= to_x01(CA1);
    ca2_i <= to_x01(CA2);
    cb1_i <= to_x01(CB1);
    cb2_i <= to_x01(CB2);

    core : entity work.R65C21_core
        port map (
            clk => clk, RES_n => RES_n, PHI2 => PHI2, CS0 => CS0, CS1 => CS1, CS2_n => CS2_n, RW => RW, RS => RS,
            D_I => d_i, D_O => d_o, D_OE => d_oe, IRQA_OE => irqa_oe, IRQB_OE => irqb_oe,
            PA_I => pa_i, PA_O => pa_o, PA_OE => pa_oe,
            CA1 => ca1_i, CA2_I => ca2_i, CA2_O => ca2_o, CA2_OE => ca2_oe,
            PB_I => pb_i, PB_O => pb_o, PB_OE => pb_oe,
            CB1 => cb1_i, CB2_I => cb2_i, CB2_O => cb2_o, CB2_OE => cb2_oe);

    bits : for i in 0 to 7 generate
        PA(i) <= pa_o(i) when pa_oe(i) = '1' else 'Z';
        PB(i) <= pb_o(i) when pb_oe(i) = '1' else 'Z';
    end generate;
    D      <= d_o   when d_oe    = '1' else (others => 'Z');
    CA2    <= ca2_o when ca2_oe  = '1' else 'Z';
    CB2    <= cb2_o when cb2_oe  = '1' else 'Z';
    IRQA_n <= '0'   when irqa_oe = '1' else 'Z';
    IRQB_n <= '0'   when irqb_oe = '1' else 'Z';
end architecture rtl;
