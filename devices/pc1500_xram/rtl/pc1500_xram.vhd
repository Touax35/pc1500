-- SPDX-License-Identifier: GPL-3.0-or-later
-- pc1500_xram: the extended RAM of the Sail emulator (XRAM=1), as a module on the connector of
-- the PC-1500 board. It is a development device and not a real Sharp module.
--
-- Same map as sail5801/src/sail/pc1500_bus.sail with lh5801_xram() = 1. The RAM is in ME0 only:
--
--   0000H-3FFFH   16 KB   Y0 low (the module area)
--   4800H-6FFFH   10 KB   S1 to S5 (AD15 = 0, AD14 = 1, AD13..AD11 = 001 to 101)
--   8000H-BFFFH   16 KB   Y2 low (the optional ROM area of the module)
--
-- Total 42 KB. The user RAM at 4000H-47FFH (S0), the display and the I/O at 7000H-7FFFH, and the
-- ROM and the LH5810 at C000H-FFFFH are on the board and not here.
--
-- 4000H-47FFH (S0) is the user RAM of the board. The preload cannot reach it. With S0_SHADOW the
-- device holds a copy of that 2 KB, loaded from the file, and answers in parallel with the board RAM.
-- Both get every write, so after the first write of a byte they agree. Until then the bus is the OR of
-- the two: the preload byte and the 00 of the board RAM. Use it to preload a program that spans 4000H.
--
-- The board has no S1 to S5 on its connector, so the middle area is decoded from AD15 to AD11.
-- The CE-155 decodes the same way (see ../ce155). Every area is gated by DME0 (ME0 with the wait
-- states), so nothing answers in ME1.
--
-- Same bus convention as HM6116 (components/rtl): synchronous write, clk much faster than the
-- bus cycle, the data bus is split into DI, DO and DOE, no tri-state. With REG_READ the read is
-- registered (one clk after AD) and the arrays map to block RAM. Power-up contents are zero, or
-- the INIT_FILE image.
--
--   ODn   read strobe, active low (MOD_OD of the board)
--   RWn   '1' = read, '0' = write (MOD_RW of the board)
-- Preload. INIT_FILE is a text file with one byte as two hex digits on each line. Line n (from 0)
-- is the byte at address n of the ME0 space. The areas above hold lines 0000H-3FFFH, 4800H-6FFFH
-- and 8000H-BFFFH, and 4000H-47FFH with S0_SHADOW. The other lines are skipped. A file that ends early leaves the rest at zero.
-- The file is read when the design is elaborated, so a synthesis puts the bytes in the block RAM.
-- tools/xram_img.py writes the file from binary images. An empty INIT_FILE gives zeros.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity pc1500_xram is
    generic (
        REG_READ  : boolean := false;
        INIT_FILE : string  := "";              -- preload image, see above
        S0_SHADOW : boolean := false            -- also hold the preload of 4000H-47FFH
    );
    port (
        clk   : in  std_logic;
        Y0    : in  std_logic;                       -- active low, 0000H-3FFFH
        Y2    : in  std_logic;                       -- active low, 8000H-BFFFH
        DME0  : in  std_logic;                       -- '1' = ME0 cycle
        ODn   : in  std_logic;
        RWn   : in  std_logic;
        AD    : in  std_logic_vector(15 downto 0);
        DI    : in  std_logic_vector(7 downto 0);
        DO    : out std_logic_vector(7 downto 0);
        DOE   : out std_logic                        -- '1' = the device drives the bus
    );
end entity pc1500_xram;

architecture rtl of pc1500_xram is
    constant MID_BYTES : positive := 10240;          -- 4800H-6FFFH
    type ram_t is array (natural range <>) of std_logic_vector(7 downto 0);

    -- The bytes of the file in the area [base, base + size).
    impure function load(base : natural; size : natural) return ram_t is
        file f : text;
        variable l : line;
        variable r : ram_t(0 to size - 1) := (others => (others => '0'));
        variable v : std_logic_vector(7 downto 0);
        variable n : natural := 0;
        variable st : file_open_status;
    begin
        if INIT_FILE'length = 0 then return r; end if;
        file_open(st, f, INIT_FILE, read_mode);
        assert st = open_ok report "pc1500_xram: cannot open " & INIT_FILE severity failure;
        while not endfile(f) and n < base + size loop
            readline(f, l);
            if n >= base then
                hread(l, v);
                r(n - base) := v;
            end if;
            n := n + 1;
        end loop;
        file_close(f);
        return r;
    end function;

    function shadow_size return natural is
    begin
        if S0_SHADOW then return 2048; else return 1; end if;
    end function;

    signal ram_lo  : ram_t(0 to 16383)          := load(16#0000#, 16384);
    signal ram_mid : ram_t(0 to MID_BYTES - 1)  := load(16#4800#, MID_BYTES);
    signal ram_hi  : ram_t(0 to 16383)          := load(16#8000#, 16384);
    signal ram_s0  : ram_t(0 to shadow_size - 1) := load(16#4000#, shadow_size);

    signal sel_lo, sel_mid, sel_hi, sel_s0 : std_logic;
    signal wr_lo, wr_mid, wr_hi, wr_s0     : std_logic;
    signal do_lo, do_mid, do_hi, do_s0     : std_logic_vector(7 downto 0);
    signal ix_lo, ix_hi : natural range 0 to 16383;
    signal ix_mid       : natural range 0 to MID_BYTES - 1;
    signal ix_s0        : natural range 0 to shadow_size - 1;
    signal mid_area     : std_logic;
begin
    ix_lo <= to_integer(unsigned(AD(13 downto 0)));
    ix_hi <= to_integer(unsigned(AD(13 downto 0)));

    -- 4800H-6FFFH: AD(13 downto 11) = 001 to 101. The index is AD - 4800H, kept in range.
    mid_area <= '1' when AD(15 downto 14) = "01"
                     and unsigned(AD(13 downto 11)) >= 1 and unsigned(AD(13 downto 11)) <= 5
                else '0';
    -- The condition is repeated here (not mid_area) so that the index never leaves its range for a delta.
    ix_mid <= to_integer(unsigned(AD(13 downto 0))) - 16#0800#
                  when AD(15 downto 14) = "01" and unsigned(AD(13 downto 11)) >= 1
                       and unsigned(AD(13 downto 11)) <= 5
              else 0;

    sel_lo  <= '1' when DME0 = '1' and Y0 = '0' else '0';
    sel_hi  <= '1' when DME0 = '1' and Y2 = '0' else '0';
    sel_mid <= '1' when DME0 = '1' and mid_area = '1' else '0';
    sel_s0  <= '1' when S0_SHADOW and DME0 = '1' and AD(15 downto 11) = "01000" else '0';
    ix_s0   <= to_integer(unsigned(AD(10 downto 0))) when S0_SHADOW else 0;
    wr_s0   <= sel_s0 and not RWn;

    wr_lo  <= sel_lo  and not RWn;
    wr_mid <= sel_mid and not RWn;
    wr_hi  <= sel_hi  and not RWn;

    comb : if not REG_READ generate
        process (clk) begin
            if rising_edge(clk) then
                if wr_lo  = '1' then ram_lo(ix_lo)   <= DI; end if;
                if wr_mid = '1' then ram_mid(ix_mid) <= DI; end if;
                if wr_hi  = '1' then ram_hi(ix_hi)   <= DI; end if;
                if wr_s0  = '1' then ram_s0(ix_s0)   <= DI; end if;
            end if;
        end process;
        do_lo  <= ram_lo(ix_lo);
        do_mid <= ram_mid(ix_mid);
        do_hi  <= ram_hi(ix_hi);
        do_s0  <= ram_s0(ix_s0);
    end generate comb;

    -- One process for each array, so that the tool can use block RAM.
    reg : if REG_READ generate
        p_lo : process (clk) begin
            if rising_edge(clk) then
                if wr_lo = '1' then ram_lo(ix_lo) <= DI; end if;
                do_lo <= ram_lo(ix_lo);
            end if;
        end process;
        p_mid : process (clk) begin
            if rising_edge(clk) then
                if wr_mid = '1' then ram_mid(ix_mid) <= DI; end if;
                do_mid <= ram_mid(ix_mid);
            end if;
        end process;
        p_hi : process (clk) begin
            if rising_edge(clk) then
                if wr_hi = '1' then ram_hi(ix_hi) <= DI; end if;
                do_hi <= ram_hi(ix_hi);
            end if;
        end process;
        p_s0 : process (clk) begin
            if rising_edge(clk) then
                if wr_s0 = '1' then ram_s0(ix_s0) <= DI; end if;
                do_s0 <= ram_s0(ix_s0);
            end if;
        end process;
    end generate reg;

    DO  <= (do_lo  and (7 downto 0 => sel_lo))
        or (do_mid and (7 downto 0 => sel_mid))
        or (do_hi  and (7 downto 0 => sel_hi))
        or (do_s0  and (7 downto 0 => sel_s0));
    DOE <= '1' when (sel_lo = '1' or sel_mid = '1' or sel_hi = '1' or sel_s0 = '1') and RWn = '1' and ODn = '0' else '0';
end architecture rtl;
