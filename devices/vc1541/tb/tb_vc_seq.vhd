-- SPDX-License-Identifier: GPL-3.0-or-later
-- Runs vc_seq with a test program and prints the registers before each instruction, in the format of
-- tools/vcsim.py. Port n reads back what was written, XOR 5AH. Port 7 bit 0 selects the drive.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_vc_seq is generic (N : positive); end entity;

architecture sim of tb_vc_seq is
    signal clk, rst : std_logic := '1';
    signal ma : std_logic_vector(12 downto 0);
    signal md, mq, iod, ioq : std_logic_vector(7 downto 0);
    signal mwe, iow, dv : std_logic;
    signal ioa : std_logic_vector(3 downto 0);
    signal dbg : std_logic_vector(49 downto 0);
    type mem_t is array (0 to 8191) of std_logic_vector(7 downto 0);
    signal mem : mem_t := (others => x"00");
    type reg_t is array (0 to 15) of std_logic_vector(7 downto 0);
    signal reg : reg_t := (others => x"00");
    signal done : boolean := false;
begin
    clk <= not clk after 5 ns when not done;
    u : entity work.vc_seq port map (clk, rst, reg(7)(0), ma, md, mwe, mq, ioa, iod, iow, ioq, dbg, dv);
    ioq <= reg(to_integer(unsigned(ioa))) xor x"5A";
    process (clk)
        variable k, x : natural := 0; variable l : line;
        function i (v : std_logic_vector) return integer is begin return to_integer(unsigned(v)); end function;
    begin
        if rising_edge(clk) then
            rst <= '0';
            x := i(ma); if x >= 4096 then x := 4096 + x mod 512; end if;      -- the card buffer has 512 bytes
            mq <= mem(x); if mwe = '1' then mem(x) <= md; end if;
            if iow = '1' then reg(i(ioa)) <= iod; end if;
            if dv = '1' and not done then
                write(l, i(dbg(49 downto 37))); write(l, ' '); write(l, i(dbg(36 downto 29))); write(l, ' ');
                write(l, i(dbg(28 downto 16))); write(l, ' '); write(l, i(dbg(15 downto 3))); write(l, ' ');
                write(l, to_string(dbg(2 downto 0))); writeline(output, l);
                k := k + 1; if k = N then done <= true; end if;
            end if;
        end if;
    end process;
end architecture;
