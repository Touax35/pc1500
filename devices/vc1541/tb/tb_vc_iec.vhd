-- SPDX-License-Identifier: GPL-3.0-or-later
-- Test of vc_iec against iec_host, with iec_check on the lines. A process takes the place of the
-- sequencer: device 8, channel 1 sends three bytes, channel 2 has no data. Run: tools/test.sh iec
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vc_iec is
    generic (CLK_HZ : positive := 27000000; SPEED : positive := 1);
end entity;

architecture sim of tb_vc_iec is
    signal clk, rst : std_logic := '1';
    signal done : boolean := false;
    signal present : std_logic := '1';
    signal atn, ck, dt, res, ha, hc, hd, hr, dc, dd, dcp, ddp : std_logic := '0';
    signal go, opv, opr, rxv, last : std_logic := '0';
    signal op, err : std_logic_vector(2 downto 0) := "000";
    signal opd, rxd, drx, dtx : std_logic_vector(7 downto 0) := x"00";
    signal ctl : std_logic_vector(3 downto 0) := x"0";
    signal ctlw, txe, txw, fast : std_logic := '0';
    signal st : std_logic_vector(6 downto 0);
    signal bad, bytes, checks : natural := 0;
    type bytes_t is array (natural range <>) of integer;
    signal got, drv : bytes_t(0 to 63) := (others => -1);     -- what the host and the drive received
    signal ngot, ndrv : natural := 0;
    signal clr : std_logic := '0';
begin
    clk <= not clk after 500 ms / CLK_HZ when not done;
    ddp <= dd and present; dcp <= dc and present;
    atn <= not ha; ck <= not (hc or dcp); dt <= not (hd or ddp); res <= not hr;
    h : entity work.iec_host generic map (CLK_HZ, SPEED)
        port map (clk, rst, go, op, opd, opv, opr, rxd, rxv, '1', err, last, ck, dt, ha, hc, hd, hr);
    u : entity work.vc_iec generic map (CLK_HZ, SPEED)
        port map (clk, rst, atn, ck, dt, dc, dd, fast, ctl, ctlw, drx, dtx, txe, txw, st);
    k : entity work.iec_check generic map (SPEED) port map (atn, ck, dt, res, bad, bytes);

    process (clk) begin
        if rising_edge(clk) then
            if clr = '1' then ngot <= 0; got <= (others => -1);
            elsif rxv = '1' then got(ngot) <= to_integer(unsigned(rxd)); ngot <= ngot + 1; end if;
        end if;
    end process;

    -- the drive program
    process
        variable b, role, sa, i : natural := 0;
        procedure c (v : std_logic_vector(3 downto 0)) is
        begin ctl <= v; ctlw <= '1'; wait until rising_edge(clk); ctlw <= '0'; wait until rising_edge(clk); wait until rising_edge(clk); end procedure;
    begin
        wait until rst = '0'; wait until rising_edge(clk);
        c("0100");
        loop
            wait until rising_edge(clk);
            if clr = '1' then ndrv <= 0; drv <= (others => -1); end if;
            if st(0) = '1' then
                b := to_integer(unsigned(drx));
                if st(2) = '0' then
                    if st(1) = '1' then b := b + 256; end if;
                    drv(ndrv) <= b; ndrv <= ndrv + 1;
                elsif b = 16#28# then role := 1;
                elsif b = 16#48# then role := 2;
                elsif b >= 16#60# then sa := b mod 16;
                elsif b = 16#3F# or b = 16#5F# then role := 0;
                else role := 3; end if;
                c("11" & std_logic_vector(to_unsigned(role, 2)));
                if role = 2 and b >= 16#60# then
                    wait until rising_edge(clk) and st(6) = '1';
                    if sa = 2 then c("0100"); role := 0; i := 0;
                    else
                        i := 0;
                        while i < 3 and st(4) = '0' loop
                            dtx <= std_logic_vector(to_unsigned(16#A5# + 77 * i, 8));
                            if i = 2 then txe <= '1'; else txe <= '0'; end if;
                            txw <= '1'; wait until rising_edge(clk); txw <= '0'; wait until rising_edge(clk);
                            wait until rising_edge(clk) and st(3) = '0';
                            i := i + 1;
                        end loop;
                        if i = 3 and sa = 1 then c("0000"); end if;
                    end if;
                end if;
            end if;
        end loop;
    end process;

    process
        procedure o (code, d : natural) is
        begin
            op <= std_logic_vector(to_unsigned(code, 3)); opd <= std_logic_vector(to_unsigned(d, 8)); opv <= '1';
            wait until rising_edge(clk) and (opr = '1' or err /= "000"); opv <= '0';
            wait until rising_edge(clk); wait until rising_edge(clk);
        end procedure;
        procedure start is begin
            clr <= '1'; go <= '1'; wait until rising_edge(clk); clr <= '0'; go <= '0'; wait until rising_edge(clk);
        end procedure;
        procedure chk (ok : boolean; name : string) is begin
            checks <= checks + 1;
            if ok then report "PASS: " & name severity note; else report "FAIL: " & name & ", err " & integer'image(to_integer(unsigned(err))) & ", host bytes " & integer'image(ngot) & ", st " & to_string(st) severity error; end if;
            wait for 0 ns;
        end procedure;
    begin
        wait for 2 us; wait until rising_edge(clk); rst <= '0'; wait for 5 us;
        present <= '0'; start; o(1, 16#28#); chk(err = "001", "V-1 no drive: error 1"); o(4, 0);
        present <= '1'; wait for 5 us;
        start; o(1, 16#28#); chk(err = "000", "V-1 drive answers ATN");
        o(1, 16#6F#); o(2, 16#49#); o(2, 16#80#); o(3, 16#01#); o(1, 16#3F#); o(4, 0);
        chk(err = "000" and ndrv = 3 and drv(0) = 16#49# and drv(1) = 16#80# and drv(2) = 16#101#, "write three bytes, the last one marked");
        wait for 200 us; chk(ck = '1' and dt = '1' and atn = '1', "lines released after UNLISTEN");
        start; o(1, 16#48#); o(1, 16#61#); o(5, 0); chk(err = "000" and last = '1', "read ends with the last byte signal");
        chk(ngot = 3 and got(0) = 16#A5# and got(1) = 16#F2# and got(2) = 16#3F#, "read three bytes"); o(1, 16#5F#); o(4, 0);
        start; o(1, 16#48#); o(1, 16#61#); o(5, 1); o(1, 16#5F#); o(4, 0);
        chk(err = "000" and ngot = 1 and last = '0', "ATN stops a transfer after one byte");
        start; o(1, 16#48#); o(1, 16#62#); o(5, 0); chk(err = "100" and ngot = 0, "V-6 nothing to send: error 4"); o(4, 0);
        start; o(1, 16#2A#); o(1, 16#6F#); chk(err = "001", "VC-16 another device: error 1"); o(4, 0);
        wait for 200 us; start; fast <= '1'; o(1, 16#48#); o(1, 16#61#); o(5, 0); chk(ngot = 3 and got(1) = 16#F2#, "read with UI- times"); o(1, 16#5F#); o(4, 0);
        chk(bad = 0, "all bus times in the limits of VC-8, bytes: " & integer'image(bytes));
        report "END: " & integer'image(checks) & " checks" severity note;
        done <= true; wait;
    end process;
end architecture;
