-- SPDX-License-Identifier: GPL-3.0-or-later
-- Self-checking test of the LH5801 chip (../../rtl/LH5801.vhd: cpu5801 core plus the
-- clock, WAIT, BF, bus-control and LCD-timing logic) with a behavioural 64 KB
-- memory. Needs the cpu5801 sources.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_lh5801 is end entity;

architecture sim of tb_lh5801 is
  constant CPP : positive := 8;                       -- clk cycles per pOS period
  signal clk : std_logic := '0';
  signal resetn, wwait, brq, bfi : std_logic := '0';
  signal pos, ha, me0, me1, rwn, d_oe, od, pu, pv, disp, opf, bak, bfo, pphi : std_logic;
  signal ad : std_logic_vector(15 downto 0);
  signal d_in, d_out, h : std_logic_vector(7 downto 0);
  type mem_t is array (0 to 65535) of std_logic_vector(7 downto 0);
  signal m2000 : std_logic_vector(7 downto 0) := x"00";   -- the byte at 2000, for the checks
  signal clr2000 : std_logic := '0';                       -- clears it
  signal fails : natural := 0;
begin
  clk <= not clk after 5 ns;

  dut : entity work.LH5801
    generic map (CLK_PER_POS => CPP, HA_DIV => 64)
    port map (clk => clk, RESETn => resetn, XL => "00", pOS => pos, wWAIT => wwait, HA => ha,
              AD => ad, ME0 => me0, ME1 => me1, D_in => d_in, D_out => d_out, D_oe => d_oe,
              INN => x"FF", RWn => rwn, NMI => '0', MI => '0', HINn => ha, H => h,
              VA => '0', VB => '0', VM => '0', VDIS => '0', PU => pu, PV => pv, DISP => disp,
              OPF => opf, BAK => bak, BRQ => brq, OD => od, Pphi => pphi, BFO => bfo, BFI => bfi);

  -- Memory: one process owns it. Asynchronous read, write on clk while the CPU writes.
  memory : process (clk, ad, rwn, me0, me1)
    variable mem : mem_t := (others => x"00");
    variable loaded : boolean := false;
  begin
    if not loaded then
      -- program at 0100: LDI A,55; STA (2000); SPU; SDP; JMP 0108 (loop)
      mem(16#0100#) := x"B5"; mem(16#0101#) := x"55";
      mem(16#0102#) := x"AE"; mem(16#0103#) := x"20"; mem(16#0104#) := x"00";
      mem(16#0105#) := x"E1";
      mem(16#0106#) := x"FD"; mem(16#0107#) := x"C1";
      mem(16#0108#) := x"BA"; mem(16#0109#) := x"01"; mem(16#010A#) := x"08";
      mem(16#FFFE#) := x"01"; mem(16#FFFF#) := x"00";
      loaded := true;
    end if;
    if rising_edge(clk) then
      if d_oe = '1' and rwn = '0' and me0 = '1' and not is_x(ad) then
        mem(to_integer(unsigned(ad))) := d_out;
      end if;
      if clr2000 = '1' then mem(16#2000#) := x"00"; end if;
      m2000 <= mem(16#2000#);
    end if;
    if rwn = '1' and (me0 = '1' or me1 = '1') and not is_x(ad) then
      d_in <= mem(to_integer(unsigned(ad)));
    else
      d_in <= x"00";
    end if;
  end process;

  stim : process
    procedure chk(cond : boolean; msg : string) is
    begin
      if not cond then fails <= fails + 1; report "FAIL: " & msg severity note; end if;
    end procedure;
    variable t0, t1 : time;
    variable ad_a : std_logic_vector(15 downto 0);
  begin
    wait for 100 ns;
    chk(bfo = '1', "BFO is high before BFI");
    bfi <= '1'; wait for 20 ns; bfi <= '0'; wait for 10 ns;
    chk(bfo = '0', "BFI sets the BF flip-flop: BFO low");

    -- pOS period
    resetn <= '1';
    wait until rising_edge(pos); t0 := now; wait until rising_edge(pos); t1 := now;
    chk(t1 - t0 = CPP * 10 ns, "pOS period is CLK_PER_POS clk cycles, got " & time'image(t1 - t0));

    -- the program runs
    wait for 4 us;
    chk(m2000 = x"55", "STA stored 55 at 2000, got " & to_string(m2000));
    chk(pu = '1', "SPU set PU");
    chk(disp = '1', "SDP set DISP");
    chk(pv = '0', "PV still low");

    -- OD low in a read cycle, high in a write cycle; D_oe only in a write cycle
    for i in 1 to 40 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      if rwn = '1' and (me0 = '1' or me1 = '1') then chk(od = '0' and d_oe = '0', "read cycle: OD low, D_oe low"); end if;
      if rwn = '0' and me0 = '1' then chk(od = '1' and d_oe = '1', "write cycle: OD high, D_oe high"); end if;
    end loop;

    -- LCD phase counter: HIN = HA advances H; one phase high while DISP is set
    wait for 20 us;
    chk(h /= x"00" and (h and std_logic_vector(unsigned(h) - 1)) = x"00", "H is one-hot while DISP is set, got " & to_string(h));

    -- WAIT stretches the machine cycle: while wwait is high the address holds
    wait until rising_edge(pos); wait for 1 ns;
    wwait <= '1';
    wait until falling_edge(pos);   -- sampled here
    wait for 2 ns;
    ad_a := ad;
    wait for 10 * CPP * 10 ns;
    chk(ad = ad_a, "WAIT high holds the address");
    wwait <= '0';
    wait for 4 * CPP * 10 ns;

    -- BRQ: BAK follows, the CPU stops
    brq <= '1'; wait for 4 * CPP * 10 ns;
    chk(bak = '1', "BAK follows BRQ");
    ad_a := ad;
    wait for 10 * CPP * 10 ns;
    chk(ad = ad_a, "CPU stopped while BAK is high");
    brq <= '0'; wait for 4 * CPP * 10 ns;
    chk(bak = '0', "BAK released");

    -- reset restarts the program: clear the stored byte and run again
    resetn <= '0'; clr2000 <= '1'; wait for 100 ns; clr2000 <= '0'; wait for 10 ns;
    chk(m2000 = x"00", "byte cleared before the second run");
    resetn <= '1'; wait for 4 us;
    chk(m2000 = x"55", "program runs again after reset");

    wait for 10 ns;
    if fails = 0 then
      report "ALL CHECKS PASSED";
    else
      report integer'image(fails) & " CHECK(S) FAILED" severity failure;
    end if;
    wait;
  end process;
end architecture;
