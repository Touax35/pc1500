-- SPDX-License-Identifier: GPL-3.0-or-later
-- vc_seq: the sequencer that runs the disk commands from the microprogram ucode/dos.uc.
-- tools/vcasm.py is the assembler, tools/vcsim.py has the same behavior in Python.
--
-- Registers: A (8 bits), flags Z, C and N, pointers P and Q (13 bits), a call stack of 16 levels.
-- Instructions have 16 bits and take 2 clk (LPD, LQD, SPD, SQD, LPM, LWP: 3 or 4 clk):
--   00 ffff mm dddddddd   f: LD ADD ADC SUB SBC CMP AND OR XOR TST ST STZ INC DEC
--                         m: 0 constant d, 1 direct address d, 2 (P+d), 3 (Q+d)
--                         SUB, SBC and CMP: C = 1 when there is no borrow, as on a 6502.
--                         INC and DEC change memory and Z, N only. TST is AND without a result.
--   010 sssss dddddddd    s: see the constants below
--   011 aaaaaaaaaaaaa     LP: P := a
--   100 a...  JMP         101 a...  CALL
--   110 ccc rrrrrrrrrr    jump to pc + 1 + r when c: Z, not Z, C, not C, N, not N
-- Memory (13 bits):
--   0000H-07FFH  the 2 KB of the selected drive     0800H-0FFFH  the 2 KB of drive 0
--   1000H-11FFH  the card buffer
--   direct 00H-7FH: 0F00H-0F7FH     direct 80H-FFH: 0600H-067FH of the selected drive
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.vc_ucode_pkg.all;

entity vc_seq is
    port (
        clk    : in  std_logic;
        rst    : in  std_logic;
        drv    : in  std_logic;                          -- the selected drive
        -- memory: q is valid one clk after the address
        ma     : out std_logic_vector(12 downto 0);      -- bit 12: card buffer, bits 11 to 0: RAM
        md     : out std_logic_vector(7 downto 0);
        mwe    : out std_logic;
        mq     : in  std_logic_vector(7 downto 0);
        -- ports
        io_a   : out std_logic_vector(3 downto 0);
        io_d   : out std_logic_vector(7 downto 0);
        io_we  : out std_logic;
        io_q   : in  std_logic_vector(7 downto 0);
        -- for tests
        dbg    : out std_logic_vector(49 downto 0);      -- pc, A, P, Q, C, Z, N
        dbg_v  : out std_logic
    );
end entity;

architecture rtl of vc_seq is
    constant RETN : natural := 0;  constant ADDP : natural := 1;  constant ADDQ : natural := 2;
    constant LPD  : natural := 3;  constant LQD  : natural := 4;  constant SPD  : natural := 5;
    constant SQD  : natural := 6;  constant PHA  : natural := 7;  constant QHA  : natural := 8;
    constant PTQ  : natural := 9;  constant XPQ  : natural := 10; constant LPM  : natural := 11;
    constant JPP  : natural := 12; constant LWP  : natural := 13; constant ROLA : natural := 14;
    constant RORA : natural := 15; constant SHL  : natural := 16; constant SHR  : natural := 17;
    constant SWP  : natural := 18; constant INP  : natural := 19; constant OUTP : natural := 20;
    constant SEC  : natural := 21; constant CLC  : natural := 22; constant TPA  : natural := 23;
    constant TQA  : natural := 24; constant PAX  : natural := 25; constant QAX  : natural := 26;
    constant SP0  : natural := 27;                       -- forgets all calls

    type state_t is (BOOT, S0, S1, S2, T1, T2);
    signal s      : state_t := BOOT;
    signal pc     : unsigned(12 downto 0) := (others => '0');
    signal rom_a  : unsigned(12 downto 0);
    signal rom_en : std_logic;
    signal two    : std_logic;                           -- the instruction moves two bytes (S1, S2)
    signal ir     : std_logic_vector(15 downto 0) := (others => '0');
    signal a      : unsigned(7 downto 0) := (others => '0');
    signal p, q   : unsigned(12 downto 0) := (others => '0');
    signal z, c, n : std_logic := '0';
    type stack_t is array (0 to 15) of unsigned(12 downto 0);
    signal stack  : stack_t := (others => (others => '0'));
    signal sp     : unsigned(3 downto 0) := (others => '0');
    signal sub    : natural range 0 to 31;
    signal fn     : unsigned(3 downto 0);
    signal is_alu, is_misc, mem_op : std_logic;
    signal opnd   : unsigned(7 downto 0);
    signal res    : unsigned(8 downto 0);                -- result and carry
    signal lwp_r  : std_logic := '0';
begin
    is_alu  <= '1' when ir(15 downto 14) = "00" else '0';
    is_misc <= '1' when ir(15 downto 13) = "010" else '0';
    fn      <= unsigned(ir(13 downto 10));
    sub     <= to_integer(unsigned(ir(12 downto 8)));

    -- program memory
    two    <= '1' when is_misc = '1' and sub >= LPD and sub <= SQD else '0';
    rom_en <= '1' when s = BOOT or (s = S1 and two = '0') or s = S2 or s = T1 or s = T2 else '0';
    rom_a  <= p when s = T1 else pc;
    process (clk) begin
        if rising_edge(clk) then
            if rom_en = '1' then ir <= UCODE(to_integer(rom_a) mod UCODE'length); end if;
        end if;
    end process;

    -- memory address
    process (all)
        variable x : unsigned(12 downto 0);
        variable d : unsigned(7 downto 0);
    begin
        d := unsigned(ir(7 downto 0));
        if is_alu = '1' and ir(9) = '1' then
            if ir(8) = '0' then x := p + d; else x := q + d; end if;
        else
            if s = S2 or (s = S1 and (sub = LPD or sub = LQD)) then d(0) := '1'; end if;   -- pairs are at even addresses
            if d(7) = '0' then x := "01111" & '0' & d(6 downto 0); else x := "00110" & '0' & d(6 downto 0); end if;
        end if;
        if x(12) = '0' then
            if x(11) = '1' then x(11) := '0'; else x(11) := drv; end if;
        end if;
        ma <= std_logic_vector(x);
    end process;

    -- arithmetic
    mem_op <= '1' when fn = 12 or fn = 13 else '0';
    opnd <= unsigned(ir(7 downto 0)) when is_alu = '1' and ir(9 downto 8) = "00" else
            unsigned(io_q) when is_misc = '1' else unsigned(mq);
    process (all)
        variable x, y : unsigned(7 downto 0); variable ci : std_logic; variable r : unsigned(9 downto 0);
    begin
        x := a; y := opnd; ci := '0';
        case to_integer(fn) is
            when 2      => ci := c;
            when 3 | 5  => y := not opnd; ci := '1';
            when 4      => y := not opnd; ci := c;
            when 12     => x := opnd; y := x"01";
            when 13     => x := opnd; y := x"FF";
            when others => null;
        end case;
        r := ('0' & x & '1') + ('0' & y & ci);
        res <= r(9 downto 1);
        case to_integer(fn) is
            when 0      => res <= c & opnd;
            when 6 | 9  => res <= c & (a and opnd);
            when 7      => res <= c & (a or opnd);
            when 8      => res <= c & (a xor opnd);
            when 12 | 13 => res(8) <= c;
            when others => null;
        end case;
        if is_misc = '1' then
            res <= c & a;
            case sub is
                when ROLA => res <= a & c;
                when RORA => res <= a(0) & c & a(7 downto 1);
                when SHL  => res <= a & '0';
                when SHR  => res <= a(0) & '0' & a(7 downto 1);
                when SWP  => res <= c & a(3 downto 0) & a(7 downto 4);
                when INP  => res <= c & opnd;
                when TPA  => res <= c & p(7 downto 0);
                when TQA  => res <= c & q(7 downto 0);
                when SEC  => res(8) <= '1';
                when CLC  => res(8) <= '0';
                when others => null;
            end case;
        end if;
    end process;

    mwe <= '1' when (s = S1 and is_alu = '1' and fn >= 10 and fn <= 13)
                 or ((s = S1 or s = S2) and is_misc = '1' and (sub = SPD or sub = SQD)) else '0';
    process (all) begin
        md <= std_logic_vector(a);
        if is_alu = '1' then
            if fn = 11 then md <= x"00"; elsif mem_op = '1' then md <= std_logic_vector(res(7 downto 0)); end if;
        elsif s = S2 then
            if sub = SPD then md <= "000" & std_logic_vector(p(12 downto 8)); else md <= "000" & std_logic_vector(q(12 downto 8)); end if;
        else
            if sub = SPD then md <= std_logic_vector(p(7 downto 0)); else md <= std_logic_vector(q(7 downto 0)); end if;
        end if;
    end process;
    io_a  <= ir(3 downto 0);
    io_d  <= std_logic_vector(a);
    io_we <= '1' when s = S1 and is_misc = '1' and sub = OUTP else '0';

    process (clk)
        variable t : std_logic;
        variable pn : unsigned(12 downto 0);
    begin
        if rising_edge(clk) then
            case s is
                when BOOT => s <= S0;
                when S0 =>
                    s <= S1; pn := pc + 1;
                    if is_misc = '1' then
                        if sub = RETN then pn := stack(to_integer(sp - 1)); sp <= sp - 1; end if;
                        if sub = JPP then pn := p; end if;
                        if sub = SP0 then sp <= (others => '0'); end if;
                    else
                        case ir(15 downto 13) is
                            when "100" => pn := unsigned(ir(12 downto 0));
                            when "101" => pn := unsigned(ir(12 downto 0)); stack(to_integer(sp)) <= pc + 1; sp <= sp + 1;
                            when "110" =>
                                case ir(12 downto 11) is
                                    when "00" => t := z; when "01" => t := c; when others => t := n;
                                end case;
                                if t /= ir(10) then pn := pc + 1 + unsigned(resize(signed(ir(9 downto 0)), 13)); end if;
                            when others => null;
                        end case;
                    end if;
                    pc <= pn;
                when S1 =>
                    s <= S0;
                    if is_alu = '1' then
                        if fn < 10 then
                            c <= res(8);
                            if fn /= 5 and fn /= 9 then a <= res(7 downto 0); end if;
                        end if;
                        if fn < 10 or mem_op = '1' then
                            n <= res(7);
                            if res(7 downto 0) = 0 then z <= '1'; else z <= '0'; end if;
                        end if;
                    elsif is_misc = '1' then
                        case sub is
                            when ADDP => p <= p + unsigned(resize(signed(ir(7 downto 0)), 13));
                            when ADDQ => q <= q + unsigned(resize(signed(ir(7 downto 0)), 13));
                            when LPD  => p(7 downto 0) <= unsigned(mq); s <= S2;
                            when LQD  => q(7 downto 0) <= unsigned(mq); s <= S2;
                            when SPD | SQD => s <= S2;
                            when PHA  => p <= unsigned(ir(4 downto 0)) & a;
                            when QHA  => q <= unsigned(ir(4 downto 0)) & a;
                            when PTQ  => q <= p;
                            when XPQ  => q <= p; p <= q;
                            when PAX  => p <= p + a;
                            when QAX  => q <= q + a;
                            when LPM | LWP => s <= T1; if sub = LWP then lwp_r <= '1'; else lwp_r <= '0'; end if;
                            when ROLA | RORA | SHL | SHR | SWP | INP | TPA | TQA | SEC | CLC =>
                                a <= res(7 downto 0); c <= res(8);
                                if sub /= SEC and sub /= CLC then
                                    n <= res(7);
                                    if res(7 downto 0) = 0 then z <= '1'; else z <= '0'; end if;
                                end if;
                            when others => null;
                        end case;
                    elsif ir(15 downto 13) = "011" then p <= unsigned(ir(12 downto 0));
                    end if;
                when S2 =>
                    s <= S0;
                    if sub = LPD then p(12 downto 8) <= unsigned(mq(4 downto 0)); end if;
                    if sub = LQD then q(12 downto 8) <= unsigned(mq(4 downto 0)); end if;
                when T1 => s <= T2;
                when T2 =>                               -- ir has the word at P
                    s <= S0;
                    if lwp_r = '1' then p <= unsigned(ir(12 downto 0));
                    else
                        a <= unsigned(ir(7 downto 0)); p <= p + 1; n <= ir(7);
                        if ir(7 downto 0) = x"00" then z <= '1'; else z <= '0'; end if;
                    end if;
            end case;
            if rst = '1' then s <= BOOT; pc <= (others => '0'); sp <= (others => '0'); end if;
        end if;
    end process;

    dbg   <= std_logic_vector(pc) & std_logic_vector(a) & std_logic_vector(p) & std_logic_vector(q) & c & z & n;
    dbg_v <= '1' when s = S0 and rst = '0' else '0';
end architecture;
