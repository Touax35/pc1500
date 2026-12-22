-- SPDX-License-Identifier: GPL-3.0-or-later
-- vc_port: the test port. A host writes a list of bus operations over the sideband of the KVM1500
-- bridge, and iec_host runs it with the right bus times.
-- Host addresses (sideband 8000H + sb_addr):
--   8200H  write: bit 0 start the list, bit 1 stop. Read: bit 0 busy, bits 6:4 error, bit 7 last byte seen
--   8201H, 8202H  number of operations in the list, high byte first
--   8203H, 8204H  read: number of received bytes since the start, high byte first
--   8205H, 8206H  number of received bytes that the host has read, high byte first
--   8207H, 8208H  image of the first and of the second drive. A write to 8208H uses both
--   8209H  read: lamps of the drives
--   C000H-C7FFH  the list: operation, data, operation, data... See iec_host.vhd
--   D000H-D7FFH  received bytes. Byte n is at n mod 2048. The drive waits when 2048 bytes are not read
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vc_port is
    generic (CLK_HZ : positive := 27000000; SPEED : positive := 1);
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        sb_addr    : in  std_logic_vector(14 downto 0);
        sb_we      : in  std_logic;
        sb_wdata   : in  std_logic_vector(7 downto 0);
        sb_rdata   : out std_logic_vector(7 downto 0);   -- valid one clk after the address
        sb_sel     : out std_logic;
        img0, img1 : out std_logic_vector(7 downto 0);
        img_we     : out std_logic;
        lamps      : in  std_logic_vector(4 downto 0);
        clk_i      : in  std_logic;
        data_i     : in  std_logic;
        atn_pull   : out std_logic;
        clk_pull   : out std_logic;
        data_pull  : out std_logic;
        reset_pull : out std_logic
    );
end entity;

architecture rtl of vc_port is
    type mem_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    signal ops, rxm : mem_t := (others => x"00");
    signal regs_s, ops_s, rx_s : std_logic;
    signal in_reg, in_rx : std_logic := '0';
    signal reg_q, rxm_q, ops_q : std_logic_vector(7 downto 0) := x"00";
    signal nops    : unsigned(10 downto 0) := (others => '0');
    signal k       : unsigned(10 downto 0) := (others => '0');
    signal wp, rp  : unsigned(15 downto 0) := (others => '0');
    signal i0, i1  : std_logic_vector(7 downto 0) := x"FF";
    signal go, stop, run, half, room : std_logic := '0';
    type fetch_t is (F0, F1, F2, F3, EXEC);
    signal f       : fetch_t := F0;
    signal op      : std_logic_vector(2 downto 0) := "000";
    signal opd     : std_logic_vector(7 downto 0) := x"00";
    signal opv, opr, rxv, last : std_logic;
    signal rxd     : std_logic_vector(7 downto 0);
    signal err     : std_logic_vector(2 downto 0);
    signal hrst    : std_logic;
begin
    regs_s <= '1' when sb_addr(14 downto 8) = "0000010" else '0';
    ops_s  <= '1' when sb_addr(14 downto 11) = "1000" else '0';
    rx_s   <= '1' when sb_addr(14 downto 11) = "1010" else '0';
    img0 <= i0; img1 <= i1;

    process (clk) begin
        if rising_edge(clk) then
            if sb_we = '1' and ops_s = '1' then ops(to_integer(unsigned(sb_addr(10 downto 0)))) <= sb_wdata; end if;
            ops_q <= ops(to_integer(k(9 downto 0) & half));
        end if;
    end process;
    process (clk) begin
        if rising_edge(clk) then
            if rxv = '1' then rxm(to_integer(wp(10 downto 0))) <= rxd; end if;
            rxm_q <= rxm(to_integer(unsigned(sb_addr(10 downto 0))));
        end if;
    end process;

    process (clk) begin
        if rising_edge(clk) then
            go <= '0'; stop <= '0'; img_we <= '0';
            in_reg <= regs_s; in_rx <= rx_s;
            if sb_we = '1' and regs_s = '1' then
                case sb_addr(3 downto 0) is
                    when x"0" => go <= sb_wdata(0); stop <= sb_wdata(1);
                    when x"1" => nops(10 downto 8) <= unsigned(sb_wdata(2 downto 0));
                    when x"2" => nops(7 downto 0) <= unsigned(sb_wdata);
                    when x"5" => rp(15 downto 8) <= unsigned(sb_wdata);
                    when x"6" => rp(7 downto 0) <= unsigned(sb_wdata);
                    when x"7" => i0 <= sb_wdata;
                    when x"8" => i1 <= sb_wdata; img_we <= '1';
                    when others => null;
                end case;
            end if;
            case sb_addr(3 downto 0) is
                when x"0" => reg_q <= last & err & "000" & run;
                when x"1" => reg_q <= "00000" & std_logic_vector(nops(10 downto 8));
                when x"2" => reg_q <= std_logic_vector(nops(7 downto 0));
                when x"3" => reg_q <= std_logic_vector(wp(15 downto 8));
                when x"4" => reg_q <= std_logic_vector(wp(7 downto 0));
                when x"7" => reg_q <= i0;
                when x"8" => reg_q <= i1;
                when x"9" => reg_q <= "000" & lamps;
                when others => reg_q <= x"00";
            end case;

            if wp - rp < 2048 then room <= '1'; else room <= '0'; end if;
            if rxv = '1' then wp <= wp + 1; end if;
            -- run the list
            case f is
                when F0 =>
                    half <= '0';
                    if run = '1' then
                        if k = nops then run <= '0'; else f <= F1; end if;
                    end if;
                when F1 => half <= '1'; f <= F2;
                when F2 => op <= ops_q(2 downto 0); f <= F3;
                when F3 => opd <= ops_q; f <= EXEC;
                when EXEC =>
                    if opr = '1' then k <= k + 1; f <= F0;
                    elsif err /= "000" then run <= '0'; f <= F0; end if;
            end case;
            if go = '1' then run <= '1'; k <= (others => '0'); wp <= (others => '0'); rp <= (others => '0'); f <= F0; end if;
            if rst = '1' or stop = '1' then run <= '0'; f <= F0; end if;
            if rst = '1' then i0 <= x"FF"; i1 <= x"FF"; end if;
        end if;
    end process;
    opv  <= '1' when f = EXEC else '0';
    hrst <= rst or stop;
    sb_sel   <= in_reg or in_rx;
    sb_rdata <= reg_q when in_reg = '1' else rxm_q;

    host : entity work.iec_host
        generic map (CLK_HZ => CLK_HZ, SPEED => SPEED)
        port map (clk => clk, rst => hrst, go => go, op => op, op_d => opd, op_valid => opv, op_ready => opr,
                  rx_data => rxd, rx_valid => rxv, rx_room => room, err => err, last => last,
                  clk_i => clk_i, data_i => data_i, atn_pull => atn_pull, clk_pull => clk_pull,
                  data_pull => data_pull, reset_pull => reset_pull);
end architecture;
