-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : HD14569B / rtl
-- File                : components/rtl/HD14569B.vhd
-- Purpose             : Synthesisable version of components/sim/HD14569B.vhd, the Hitachi
--                       HD14569B (MC14569B type) programmable divide-by-N counter.
-- Source              : Technical_Reference_Manuals/datasheet/MC14569B-D.pdf
--
-- The behaviour is the behaviour of the simulation model (see its header):
-- N = DP_B * W_A + DP_A, binary or BCD stages, N = 0 gives the full count,
-- N = 1 gives no output, CF = '0' gives the full count, a new N takes effect at
-- the next load, Q only when the count is 128 or more.
--
-- Differences from the simulation model:
--   * clk is a new port. The pin clock is CLK_EN: the counter steps at a rising
--     clk edge where CLK_EN = '1' (one step for each rising edge of the pin
--     clock). PE_OUT and Q change at those steps only, so PE_OUT is high for one
--     pin-clock period, as in the simulation model.
--   * No propagation delay and no check of undefined DP inputs.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity HD14569B is
    port (
        clk    : in  std_logic;                     -- model clock (not a chip pin)
        CLK_EN : in  std_logic;                     -- pin 9, as a one-clk pulse per rising edge
        DP_A   : in  std_logic_vector(3 downto 0);  -- DP A4..A1 (bit 0 = A1, pin 3)
        DP_B   : in  std_logic_vector(3 downto 0);  -- DP B4..B1 (bit 0 = B1, pin 11)
        CTL_A  : in  std_logic;                     -- pin 2, '0' = binary, '1' = BCD
        CTL_B  : in  std_logic;                     -- pin 10, '0' = binary, '1' = BCD
        CF     : in  std_logic;                     -- pin 7, cascade feedback
        PE_OUT : out std_logic;                     -- pin 1, zero detect
        Q      : out std_logic                      -- pin 15
    );
end entity HD14569B;

architecture rtl of HD14569B is
    signal n_div : natural range 0 to 256;        -- division ratio N from the DP pins
    signal cnt   : natural range 0 to 256 := 0;   -- down counter
    signal zd    : std_logic := '0';              -- zero-detect pulse (PE_OUT)
    signal q_msb : std_logic := '0';              -- Q output
begin
    -- Programmed ratio N = DP_B * W_A + DP_A, where W_A is the radix of stage A
    -- (16 binary, 10 BCD). A digit above its radix is clamped to the top digit.
    process (DP_A, DP_B, CTL_A, CTL_B, CF)
        variable a, b, wa, wb : natural range 0 to 16;
    begin
        a := to_integer(unsigned(DP_A));
        b := to_integer(unsigned(DP_B));
        if CTL_A = '1' then wa := 10; else wa := 16; end if;
        if CTL_B = '1' then wb := 10; else wb := 16; end if;
        if a >= wa then a := wa - 1; end if;
        if b >= wb then b := wb - 1; end if;
        if CF = '0' or (a = 0 and b = 0) then
            n_div <= wa * wb;                    -- full count
        else
            n_div <= b * wa + a;
        end if;
    end process;

    -- Down counter. One step per CLK_EN pulse: reload with N and pulse PE_OUT
    -- when the count reaches 1 (or 0), else decrement.
    process (clk)
        variable c : natural range 0 to 256;
    begin
        if rising_edge(clk) then
            if CLK_EN = '1' then
                c := cnt;
                if n_div = 1 then                -- illegal state: no output
                    c  := 0;
                    zd <= '0';
                elsif c <= 1 then
                    c  := n_div;
                    zd <= '1';
                else
                    c  := c - 1;
                    zd <= '0';
                end if;
                cnt <= c;
                if n_div >= 128 and c >= 128 then q_msb <= '1'; else q_msb <= '0'; end if;
            end if;
        end if;
    end process;

    PE_OUT <= zd;
    Q      <= q_msb;
end architecture rtl;
