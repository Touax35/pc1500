-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H074 / rtl
-- File                : components/rtl/TC40H074.vhd
-- Purpose             : Synthesisable model of the Toshiba TC40H074, dual D flip-flop
--                       with preset and clear (74HC74 function).
-- Documentation       : devices/ce158/doc/CE158_connections.md
--
-- Each flip-flop takes D on the rising edge of CK. PR_n and CL_n are asynchronous
-- and active low. PR_n = CL_n = 0 gives Q = Q_n = 1 (74HC74 truth table).
-- Index 1 is the flip-flop on pins 1-6, index 2 the one on pins 8-13.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H074 is
    port (
        D    : in  std_logic_vector(1 to 2);   -- data input
        CK   : in  std_logic_vector(1 to 2);   -- clock, active on the rising edge
        PR_n : in  std_logic_vector(1 to 2);   -- asynchronous preset, active low
        CL_n : in  std_logic_vector(1 to 2);   -- asynchronous clear, active low
        Q    : out std_logic_vector(1 to 2);
        Q_n  : out std_logic_vector(1 to 2)    -- normally the inverse of Q
    );
end entity TC40H074;

architecture rtl of TC40H074 is
begin
    ff : for i in 1 to 2 generate
        -- Preset and clear are tested before the clock edge: they override it.
        process (CK(i), PR_n(i), CL_n(i))
        begin
            if PR_n(i) = '0' and CL_n(i) = '0' then
                Q(i) <= '1';  Q_n(i) <= '1';
            elsif PR_n(i) = '0' then
                Q(i) <= '1';  Q_n(i) <= '0';
            elsif CL_n(i) = '0' then
                Q(i) <= '0';  Q_n(i) <= '1';
            elsif rising_edge(CK(i)) then
                Q(i) <= D(i);  Q_n(i) <= not D(i);
            end if;
        end process;
    end generate;
end architecture rtl;
