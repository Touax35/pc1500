-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC40H074 / sim
-- File                : T5810/CE158/src/TC40H074.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC40H074, dual D flip-flop
--                       with preset and clear (74HC74 function).
-- Documentation       : T5810/CE158/doc/CE158_connections.md
--
-- Each flip-flop takes D on the rising edge of CK. PR_n and CL_n are asynchronous
-- and active low. PR_n = CL_n = 0 gives Q = Q_n = 1 (74HC74 truth table).
-- Index 1 is the flip-flop on pins 1-6, index 2 the one on pins 8-13.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity TC40H074 is
    generic (TPD : time := 15 ns);                 -- clock or preset to output
    port (
        D    : in  std_logic_vector(1 to 2);
        CK   : in  std_logic_vector(1 to 2);
        PR_n : in  std_logic_vector(1 to 2);
        CL_n : in  std_logic_vector(1 to 2);
        Q    : out std_logic_vector(1 to 2);
        Q_n  : out std_logic_vector(1 to 2)
    );
end entity TC40H074;

architecture sim of TC40H074 is
begin
    ff : for i in 1 to 2 generate
        process (CK(i), PR_n(i), CL_n(i))
        begin
            if PR_n(i) = '0' and CL_n(i) = '0' then
                Q(i) <= '1' after TPD;  Q_n(i) <= '1' after TPD;
            elsif PR_n(i) = '0' then
                Q(i) <= '1' after TPD;  Q_n(i) <= '0' after TPD;
            elsif CL_n(i) = '0' then
                Q(i) <= '0' after TPD;  Q_n(i) <= '1' after TPD;
            elsif rising_edge(CK(i)) then
                Q(i) <= To_X01(D(i)) after TPD;  Q_n(i) <= not To_X01(D(i)) after TPD;
            end if;
        end process;
    end generate;
end architecture sim;
