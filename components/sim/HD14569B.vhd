-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : HD14569B / sim
-- File                : components/sim/HD14569B.vhd
-- Purpose             : SIMULATION MODEL of the Hitachi HD14569B (MC14569B type),
--                       programmable divide-by-N dual 4-bit binary/BCD down counter.
-- Documentation       : devices/ce158/doc/CE158_connections.md
-- Source              : onsemi MC14569B data sheet, Rev. 9
--                       (Technical_Reference_Manuals/datasheet/MC14569B-D.pdf)
--
-- Pin names: HD14569B (CE-158 service manual) = MC14569B (data sheet).
--   PE OUT (1) = Zero Detect, CTL A (2) = CTL1, DP A1..A4 (3..6) = P0..P3,
--   CF (7) = Cascade Feedback, Clock (9), CTL B (10) = CTL2,
--   DP B1..B4 (11..14) = P4..P7, Q (15).
--
-- Behaviour from the data sheet:
--   - The counter counts down on each rising edge of CLK.
--   - CTL = '0' selects binary (stage weight 16), CTL = '1' selects BCD (10).
--   - N = DP_B * W_A + DP_A. N is loaded again when the count reaches 1, so a
--     new N takes effect at the next load.
--   - PE_OUT is high for one CLK period every N clocks (CLK / N).
--   - N = 0 gives the full count: 256 (binary/binary), 160 (one BCD stage),
--     100 (BCD/BCD).
--   - N = 1 is illegal: PE_OUT and Q stay low.
--   - Q is the last stage of the most significant counter. It is active only
--     when P7 (DP_B bit 3) is high. In the model, Q is bit 7 of the binary count.
--   - CF = '0' inhibits the preset load: the ratio is the full count.
--   - Typical delay at VDD = 5 V: 420 ns (PE OUT rise), 380 ns (PE OUT fall).
-- The CE-158 ties CTL A, CTL B low (binary) and CF high, and uses PE OUT.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity HD14569B is
    generic (TPD : time := 400 ns);
    port (
        CLK    : in  std_logic;                     -- pin 9
        DP_A   : in  std_logic_vector(3 downto 0);  -- DP A4..A1 (bit 0 = A1, pin 3)
        DP_B   : in  std_logic_vector(3 downto 0);  -- DP B4..B1 (bit 0 = B1, pin 11)
        CTL_A  : in  std_logic;                     -- pin 2, '0' = binary, '1' = BCD
        CTL_B  : in  std_logic;                     -- pin 10, '0' = binary, '1' = BCD
        CF     : in  std_logic := '1';              -- pin 7, cascade feedback
        PE_OUT : out std_logic;                     -- pin 1, zero detect
        Q      : out std_logic                      -- pin 15
    );
end entity HD14569B;

architecture sim of HD14569B is
    signal n_div  : natural;
    signal zd     : std_logic := '0';
    signal q_msb  : std_logic := '0';
begin
    -- Programmed ratio. An undefined DP bit counts as 0 (and is reported).
    process (DP_A, DP_B, CTL_A, CTL_B, CF)
        variable a, b, wa, wb : natural;
    begin
        assert Is_X(DP_A & DP_B) = false
            report "HD14569B: undefined DP input" severity warning;
        a := to_integer(unsigned(To_01(DP_A)));
        b := to_integer(unsigned(To_01(DP_B)));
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

    process (CLK)
        variable cnt : natural := 0;
    begin
        if rising_edge(CLK) then
            if n_div = 1 then                    -- illegal state: no output
                cnt := 0;
                zd  <= '0';
            elsif cnt <= 1 then
                cnt := n_div;
                zd  <= '1';
            else
                cnt := cnt - 1;
                zd  <= '0';
            end if;
            if n_div >= 128 and cnt >= 128 then q_msb <= '1'; else q_msb <= '0'; end if;
        end if;
    end process;

    PE_OUT <= zd after TPD;
    Q      <= q_msb after TPD;
end architecture sim;
