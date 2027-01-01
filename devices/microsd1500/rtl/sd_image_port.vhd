-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================
-- Disk images on a FAT32 card, between the LH5810 and sd_spi_port.
--
--   LH5810  <->  sd_image_port  <->  sd_spi_port  <->  microSD pins
--
-- It has the ports of sd_spi_port, and PLAIN, and replaces it. The program keeps its view
-- of a card without a file system: it starts the card and reads and writes
-- blocks with CMD17 and CMD24. All bytes pass unchanged, except the address of
-- these two commands. The block number chooses the image file (WINDOWS below):
--
--   blocks    0 to 1023    A.IMG
--   blocks 1024 to 2047    B.IMG
--   blocks 2048 to 4095    D.IMG
--   blocks 4096 and up     C.IMG
--
-- The state machine holds "ready" low after the last byte of the command while
-- it looks for the block in the file. The program already waits for ready
-- without a time limit, so it only sees a slower byte.
--
-- The first CMD17 or CMD24 after a CMD0 mounts the card: MBR (partition type
-- 0B or 0C) or a volume without MBR, then the root folder. A file may be
-- fragmented. For each file one run of consecutive clusters is kept, so a file
-- in one piece needs each FAT sector only once.
--
-- It never writes by itself. The FAT and the folders never change, and a write
-- of the program goes only to a cluster of an image file.
--
-- Answers of this block instead of the card (R1):
--   40  no such file, after the end of the file, or the FAT32 is not readable
--   04  a command that could change or read the card outside the files (CMD18,
--       CMD25, CMD32, CMD38...)
--
-- PLAIN = 1 turns the translation off: all commands go to the card unchanged. The
-- ROM of microsd1500 uses it (PC4), because it reads FAT32 itself.
--
-- RAW: a card whose block 0 has no 55AA signature has no file system. It works
-- as before, without translation.
-- ============================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sd_image_port is
    generic (
        RAW : boolean := true                         -- accept the old cards
    );
    port (
        clk     : in  std_logic;
        pb      : in  std_logic_vector(7 downto 0);
        pa      : out std_logic_vector(7 downto 0);
        pc      : in  std_logic_vector(3 downto 0);
        plain   : in  std_logic := '0';               -- '1' = no translation
        ready   : out std_logic;
        crc_ok  : out std_logic;
        sd_cs_n : out std_logic;
        sd_sclk : out std_logic;
        sd_mosi : out std_logic;
        sd_miso : in  std_logic;
        -- bits 3..0: D.IMG to A.IMG found. bit 4: mounted. bit 5: old card
        status  : out std_logic_vector(5 downto 0)
    );
end entity sd_image_port;

architecture rtl of sd_image_port is
    -- Disk windows, in the order of the block numbers
    constant NWIN : positive := 4;
    type win_t is record
        first : natural;                              -- first block
        drive : natural range 0 to 3;                 -- 0 = A.IMG
    end record;
    type wins_t is array (0 to NWIN - 1) of win_t;
    constant WINDOWS : wins_t := ((0, 0), (1024, 1), (2048, 3), (4096, 2));

    constant IW   : positive := 20;                   -- bits of a block number in a file: 512 MB
    constant ROOT : natural := 4;                     -- the root folder, in the tables of files

    subtype byte_t is std_logic_vector(7 downto 0);
    subtype u32_t  is unsigned(31 downto 0);
    subtype clus_t is unsigned(27 downto 0);
    subtype idx_t  is unsigned(IW - 1 downto 0);

    -- CRC7 of a command, x^7 + x^3 + 1
    function crc7(crc : std_logic_vector(6 downto 0); d : byte_t) return std_logic_vector is
        variable c  : std_logic_vector(6 downto 0) := crc;
        variable fb : std_logic;
    begin
        for i in 7 downto 0 loop
            fb   := c(6) xor d(i);
            c    := c(5 downto 0) & fb;
            c(3) := c(3) xor fb;
        end loop;
        return c;
    end function;

    type state_t is (
        IDLE, XFER, PASSED,                           -- bytes of the program
        DECODE, WINDOW, FILE_IDX, REFUSE,             -- a CMD17 or CMD24
        CALC_FAT, CALC_DATA, CALC_SIZE, CALC_MAX, DIR_NEXT, DIR_IDX,     -- mount
        RUN_LOAD, RUN_CHECK, RUN_HIT, SHIFT, ADD_BASE,                   -- cluster to block
        CMD_SELECT, CMD_BYTE, CMD_SENT,               -- send a command
        RD_R1, RD_TOKEN, RD_BYTE, RD_CRC, RD_END, RD_DONE);    -- read a sector
    signal st, ret : state_t := IDLE;

    -- sd_spi_port
    signal c_pb, c_rx : byte_t := (others => '1');
    signal c_go, c_ready, c_crc_ok : std_logic := '0';
    signal c_pc : std_logic_vector(3 downto 0);
    signal c_cs : std_logic := '0';                   -- registered, so that the pin has no glitch

    -- program side
    signal seen    : std_logic := '0';                -- PC2 of the last byte
    signal rx      : byte_t := (others => '1');
    type track_t is (T_CMD, T_ARGS, T_TAKE, T_ANSWER, T_W_R1, T_W_TOKEN, T_W_DATA);
    signal track   : track_t := T_CMD;
    signal tcnt    : unsigned(9 downto 0) := (others => '0');
    signal cmd     : std_logic_vector(5 downto 0) := (others => '0');
    signal answer  : byte_t := (others => '0');

    -- state machine side
    signal eng, e_cs, e_clr, mine : std_logic := '0';
    signal lba     : u32_t := (others => '0');        -- block of the program, then of the card
    signal op      : std_logic_vector(5 downto 0) := (others => '0');
    signal a       : u32_t := (others => '0');        -- address of the command on the card
    signal crc     : std_logic_vector(6 downto 0) := (others => '0');
    signal n       : unsigned(2 downto 0) := (others => '0');
    signal tries   : unsigned(17 downto 0) := (others => '0');
    signal i       : unsigned(8 downto 0) := (others => '0');
    signal w       : std_logic_vector(31 downto 8) := (others => '0');    -- last three bytes
    signal fail    : std_logic := '0';
    type what_t is (W_BOOT, W_DIR, W_FAT);
    signal what    : what_t := W_BOOT;

    -- volume
    signal mounted, is_raw, second : std_logic := '0';
    signal part, part_new, fat_lba, data_lba, fatsz, totsec : u32_t := (others => '0');
    signal rsvd    : unsigned(15 downto 0) := (others => '0');
    signal two_fats, bpb_ok, sig_ok, part_type, part_ok : std_logic := '0';
    signal spc     : unsigned(2 downto 0) := (others => '0');             -- log2 of the blocks in a cluster
    signal max_clus : clus_t := (others => '0');

    -- folder
    signal diridx  : unsigned(11 downto 0) := (others => '0');            -- at most 65536 entries
    signal match, dir_end : std_logic := '0';
    signal m_drive : unsigned(1 downto 0) := (others => '0');
    signal m_clus  : clus_t := (others => '0');

    -- files: A to D, and the root folder. A run: clusters idx .. idx + len - 1 of the file are
    -- the clusters clus .. clus + len - 1 of the card.
    type run_t is record
        idx  : idx_t;
        clus : clus_t;
        len  : idx_t;
    end record;
    constant NO_RUN : run_t := ((others => '0'), (others => '0'), (others => '0'));
    type runs_t is array (0 to 4) of run_t;
    type firsts_t is array (0 to 4) of clus_t;
    type sizes_t is array (0 to 3) of unsigned(IW downto 0);
    signal runs    : runs_t := (others => NO_RUN);
    signal firsts  : firsts_t := (others => (others => '0'));
    signal sizes   : sizes_t := (others => (others => '0'));              -- in blocks
    signal found   : std_logic_vector(3 downto 0) := (others => '0');

    signal f       : natural range 0 to 4 := 0;       -- the file
    signal rel     : idx_t := (others => '0');        -- block in the file
    signal want    : idx_t := (others => '0');        -- cluster in the file
    signal run     : run_t := NO_RUN;
    signal last    : clus_t := (others => '0');       -- last cluster of the run
    signal slot    : unsigned(6 downto 0) := (others => '0');             -- FAT entry to take
    signal follow, eoc, bad : std_logic := '0';
    signal sh      : u32_t := (others => '0');
    signal shn     : unsigned(2 downto 0) := (others => '0');

    signal hit     : std_logic;
    signal off     : unsigned(6 downto 0);
begin
    u_spi : entity work.sd_spi_port
        port map (clk => clk, pb => c_pb, pa => c_rx, pc => c_pc, ready => c_ready, crc_ok => c_crc_ok,
                  sd_cs_n => sd_cs_n, sd_sclk => sd_sclk, sd_mosi => sd_mosi, sd_miso => sd_miso);
    c_pc(3) <= e_clr when eng = '1' else pc(3);
    c_pc(2 downto 0) <= c_go & pc(1) & c_cs;

    pa     <= rx;
    ready  <= '1' when st = IDLE and pc(2) = seen else '0';
    crc_ok <= c_crc_ok;
    status <= is_raw & mounted & found;

    hit <= '1' when want >= run.idx and want - run.idx < run.len else '0';
    -- the block in the cluster
    g_off : for b in 0 to 6 generate
        off(b) <= rel(b) when b < to_integer(spc) else '0';
    end generate;

    process (clk)
        variable b    : byte_t;
        variable d32  : u32_t;
        variable next_c : clus_t;
        variable j    : natural range 0 to 31;

        -- send a byte to the card, then go to r
        procedure send(d : byte_t; r : state_t) is
        begin
            c_pb <= d;
            c_go <= not c_go;
            ret  <= r;
            st   <= XFER;
        end procedure;

        -- read the sector s of the card, for k
        procedure read_sector(s : u32_t; k : what_t) is
        begin
            a    <= s;
            op   <= "010001";
            what <= k;
            mine <= '1';
            fail <= '0';
            i    <= (others => '0');
            e_cs <= '0';
            send(x"FF", CMD_SELECT);
        end procedure;

        -- a byte of a sector, number i
        procedure take(d : byte_t) is
        begin
            d32 := unsigned(d & w);                   -- the last four bytes, low byte first
            w   <= d & w(31 downto 16);
            case what is
                when W_BOOT =>
                    case to_integer(i) is
                        when 0        => bpb_ok <= '1'; part_ok <= '0'; part_type <= '0'; sig_ok <= '1';
                        when 11 | 17 | 18 | 22 | 23 =>                     -- FAT32: no root size, no FAT16 size
                            if d /= x"00" then bpb_ok <= '0'; end if;
                        when 12       => if d /= x"02" then bpb_ok <= '0'; end if;
                        when 13       =>
                            case d is
                                when x"01" => spc <= "000"; when x"02" => spc <= "001";
                                when x"04" => spc <= "010"; when x"08" => spc <= "011";
                                when x"10" => spc <= "100"; when x"20" => spc <= "101";
                                when x"40" => spc <= "110"; when x"80" => spc <= "111";
                                when others => bpb_ok <= '0';
                            end case;
                        when 15       => rsvd <= d32(31 downto 16);
                        when 16       =>
                            two_fats <= d(1);
                            if d /= x"01" and d /= x"02" then bpb_ok <= '0'; end if;
                        when 35       => totsec <= d32;
                        when 39       =>
                            fatsz <= d32;
                            if d32 = 0 then bpb_ok <= '0'; end if;
                        when 47       => firsts(ROOT) <= d32(27 downto 0);
                        when 450 | 466 | 482 | 498 =>
                            if d = x"0B" or d = x"0C" then part_type <= not part_ok; end if;
                        when 457 | 473 | 489 | 505 =>
                            if part_type = '1' then part_new <= d32; part_ok <= '1'; end if;
                            part_type <= '0';
                        when 510      => if d /= x"55" then sig_ok <= '0'; end if;
                        when 511      => if d /= x"AA" then sig_ok <= '0'; end if;
                        when others   => null;
                    end case;

                when W_DIR =>
                    j := to_integer(i(4 downto 0));
                    case j is
                        when 0        =>
                            if d = x"00" then dir_end <= '1'; end if;
                            m_drive <= unsigned(d(1 downto 0)) - 1;
                            if d = x"41" or d = x"42" or d = x"43" or d = x"44" then match <= not dir_end;
                            else match <= '0'; end if;
                        when 1 to 7   => if d /= x"20" then match <= '0'; end if;
                        when 8        => if d /= x"49" then match <= '0'; end if;
                        when 9        => if d /= x"4D" then match <= '0'; end if;
                        when 10       => if d /= x"47" then match <= '0'; end if;
                        when 11       => if (d and x"18") /= x"00" then match <= '0'; end if;   -- folder, label, long name
                        when 21       => m_clus(27 downto 16) <= d32(27 downto 16);
                        when 27       => m_clus(15 downto 0) <= d32(31 downto 16);
                        when 31       =>
                            if match = '1' then
                                firsts(to_integer(m_drive)) <= m_clus;
                                found(to_integer(m_drive)) <= '1';
                                if d32(31 downto 9 + IW) /= 0 then     -- more than this block can reach
                                    sizes(to_integer(m_drive)) <= (IW => '1', others => '0');
                                elsif d32(8 downto 0) /= 0 then
                                    sizes(to_integer(m_drive)) <= ('0' & d32(8 + IW downto 9)) + 1;
                                else
                                    sizes(to_integer(m_drive)) <= '0' & d32(8 + IW downto 9);
                                end if;
                            end if;
                        when others   => null;
                    end case;

                when W_FAT =>
                    next_c := d32(27 downto 0);
                    if follow = '1' and i(1 downto 0) = "11" and i(8 downto 2) = slot then
                        slot <= next_c(6 downto 0);
                        if next_c = last + 1 and next_c <= max_clus then
                            run.len <= run.len + 1;
                            last    <= next_c;
                            if slot = 127 then follow <= '0'; end if;
                        else
                            follow <= '0';
                            if hit = '1' then         -- the run is complete
                                null;
                            elsif next_c >= x"FFFFFF8" then
                                eoc <= '1';
                            elsif next_c < 2 or next_c > max_clus then
                                bad <= '1';
                            else                      -- a new run
                                run.idx  <= run.idx + run.len;
                                run.clus <= next_c;
                                run.len  <= to_unsigned(1, IW);
                                last     <= next_c;
                                if next_c(27 downto 7) = last(27 downto 7) and next_c(6 downto 0) > slot then
                                    follow <= '1';
                                end if;
                            end if;
                        end if;
                    end if;
            end case;
        end procedure;
    begin
        if rising_edge(clk) then
            if eng = '1' then c_cs <= e_cs; else c_cs <= pc(0); end if;

            case st is
                -- ------------------------------------------------ bytes of the program
                when IDLE =>
                    eng <= '0';
                    if pc(0) = '0' then track <= T_CMD; end if;
                    if pc(2) /= seen then
                        seen <= pc(2);
                        b := pb;
                        rx <= x"FF";
                        send(b, PASSED);
                        if pc(0) = '1' then
                            tcnt <= tcnt + 1;
                            case track is
                                when T_CMD =>
                                    if b(7 downto 6) = "01" and plain = '0' then
                                        cmd  <= b(5 downto 0);
                                        tcnt <= to_unsigned(1, tcnt'length);
                                        case to_integer(unsigned(b(5 downto 0))) is
                                            when 0 =>
                                                mounted <= '0'; is_raw <= '0'; found <= (others => '0');
                                                track <= T_ARGS;
                                            when 8 | 9 | 10 | 12 | 13 | 16 | 41 | 55 | 58 | 59 =>
                                                track <= T_ARGS;
                                            when others =>
                                                track <= T_TAKE;
                                                c_go <= c_go; st <= IDLE;
                                        end case;
                                    end if;
                                when T_ARGS =>
                                    if tcnt = 5 then track <= T_CMD; end if;
                                when T_TAKE =>        -- the card does not see this command
                                    c_go <= c_go; st <= IDLE;
                                    if tcnt = 5 then
                                        eng <= '1'; e_cs <= '1'; e_clr <= '0';
                                        st  <= DECODE;
                                    else
                                        lba <= lba(23 downto 0) & unsigned(b);
                                    end if;
                                when T_ANSWER =>
                                    c_go <= c_go; st <= IDLE;
                                    rx <= answer;
                                    track <= T_CMD;
                                when T_W_TOKEN =>
                                    if b = x"FE" then track <= T_W_DATA; tcnt <= (others => '0'); end if;
                                when T_W_DATA =>
                                    if tcnt = 513 then track <= T_CMD; end if;
                                when T_W_R1 => null;
                            end case;
                        end if;
                    end if;

                when XFER =>
                    if c_ready = '1' then st <= ret; end if;

                when PASSED =>
                    rx <= c_rx;
                    if track = T_W_R1 and c_rx(7) = '0' then
                        if c_rx = x"00" then track <= T_W_TOKEN; else track <= T_CMD; end if;
                    end if;
                    st <= IDLE;

                -- ------------------------------------------------ CMD17 or CMD24
                when DECODE =>
                    answer <= x"40";
                    mine   <= '0';
                    second <= '0';
                    part   <= (others => '0');
                    a      <= lba;
                    op     <= cmd;
                    if cmd /= "010001" and cmd /= "011000" then
                        answer <= x"04";
                        st <= REFUSE;
                    elsif mounted = '0' then
                        read_sector(x"00000000", W_BOOT);
                    elsif is_raw = '1' then
                        st <= CMD_SELECT;
                    else
                        st <= WINDOW;
                    end if;

                when WINDOW =>
                    for k in 0 to NWIN - 1 loop
                        if lba >= WINDOWS(k).first then
                            f   <= WINDOWS(k).drive;
                            rel <= resize(lba - WINDOWS(k).first, IW);
                        end if;
                    end loop;
                    st <= FILE_IDX;
                    if lba(31 downto IW) /= 0 then st <= REFUSE; end if;

                when FILE_IDX =>
                    want <= shift_right(rel, to_integer(spc));
                    if found(f) = '1' and rel < sizes(f) then st <= RUN_LOAD; else st <= REFUSE; end if;

                when REFUSE =>                        -- the answer is for the next byte
                    track <= T_ANSWER;
                    st <= IDLE;

                -- ------------------------------------------------ mount
                when CALC_FAT =>
                    fat_lba <= part + rsvd;
                    found   <= (others => '0');
                    runs    <= (others => NO_RUN);
                    diridx  <= (others => '0');
                    dir_end <= '0';
                    st <= CALC_DATA;
                when CALC_DATA =>
                    if two_fats = '1' then data_lba <= fat_lba + shift_left(fatsz, 1);
                    else data_lba <= fat_lba + fatsz; end if;
                    st <= CALC_SIZE;
                when CALC_SIZE =>
                    sh <= part + totsec - data_lba;
                    st <= CALC_MAX;
                when CALC_MAX =>
                    max_clus <= resize(shift_right(sh, to_integer(spc)), 28) + 1;
                    st <= DIR_IDX;
                when DIR_NEXT =>
                    diridx <= diridx + 1;
                    if dir_end = '1' or found = "1111" or diridx = 4095 then
                        mounted <= '1';
                        st <= DECODE;
                    else
                        st <= DIR_IDX;
                    end if;
                when DIR_IDX =>
                    f    <= ROOT;
                    rel  <= resize(diridx, IW);
                    want <= shift_right(resize(diridx, IW), to_integer(spc));
                    st <= RUN_LOAD;

                -- ------------------------------------------------ cluster "want" of the file f
                when RUN_LOAD =>
                    run <= runs(f);
                    if runs(f).len = 0 or want < runs(f).idx then
                        run <= ((others => '0'), firsts(f), to_unsigned(1, IW));
                    end if;
                    st <= RUN_CHECK;
                when RUN_CHECK =>
                    last <= run.clus + run.len - 1;
                    if run.clus < 2 or run.clus > max_clus then st <= REFUSE;
                    else st <= RUN_HIT; end if;
                when RUN_HIT =>
                    slot   <= last(6 downto 0);
                    follow <= '1';
                    eoc    <= '0';
                    bad    <= '0';
                    sh     <= resize(run.clus - 2 + (want - run.idx), 32);
                    shn    <= spc;
                    if hit = '1' then st <= SHIFT;
                    else read_sector(fat_lba + last(27 downto 7), W_FAT); end if;
                when SHIFT =>
                    if shn = 0 then
                        st <= ADD_BASE;
                    else
                        sh  <= shift_left(sh, 1);
                        shn <= shn - 1;
                    end if;
                when ADD_BASE =>
                    if f = ROOT then
                        read_sector(data_lba + sh + off, W_DIR);
                    else
                        a  <= data_lba + sh + off;
                        op <= cmd;
                        mine <= '0';
                        st <= CMD_SELECT;
                    end if;

                -- ------------------------------------------------ the command op with the address a
                when CMD_SELECT =>
                    e_cs <= '1';
                    n    <= (others => '0');
                    crc  <= (others => '0');
                    send(x"FF", CMD_BYTE);
                when CMD_BYTE =>
                    n <= n + 1;
                    case to_integer(n) is
                        when 0      => b := "01" & op;
                        when 1      => b := std_logic_vector(a(31 downto 24));
                        when 2      => b := std_logic_vector(a(23 downto 16));
                        when 3      => b := std_logic_vector(a(15 downto 8));
                        when 4      => b := std_logic_vector(a(7 downto 0));
                        when others => b := crc & '1';
                    end case;
                    crc <= crc7(crc, b);
                    if n = 5 then send(b, CMD_SENT); else send(b, CMD_BYTE); end if;
                when CMD_SENT =>
                    if mine = '1' then
                        tries <= (others => '0');
                        send(x"FF", RD_R1);
                    else                              -- the program reads the answer of the card
                        if cmd = "011000" then track <= T_W_R1; else track <= T_CMD; end if;
                        st <= IDLE;
                    end if;

                -- ------------------------------------------------ read a sector
                when RD_R1 =>
                    tries <= tries + 1;
                    if c_rx = x"00" then
                        tries <= (others => '0');
                        e_clr <= '1';                 -- the CRC starts after the token
                        send(x"FF", RD_TOKEN);
                    elsif c_rx(7) = '0' or tries = 16 then
                        fail <= '1';
                        st <= RD_END;
                    else
                        send(x"FF", RD_R1);
                    end if;
                when RD_TOKEN =>                      -- at most 0.2 s at 27 MHz
                    tries <= tries + 1;
                    if c_rx = x"FE" then
                        e_clr <= '0';
                        send(x"FF", RD_BYTE);
                    elsif c_rx /= x"FF" or tries = 2**18 - 1 then
                        e_clr <= '0';
                        fail <= '1';
                        st <= RD_END;
                    else
                        send(x"FF", RD_TOKEN);
                    end if;
                when RD_BYTE =>
                    take(c_rx);
                    i <= i + 1;
                    if i = 511 then send(x"FF", RD_CRC); else send(x"FF", RD_BYTE); end if;
                when RD_CRC =>
                    send(x"FF", RD_END);
                when RD_END =>
                    if c_crc_ok = '0' then fail <= '1'; end if;
                    e_cs <= '0';
                    send(x"FF", RD_DONE);
                when RD_DONE =>
                    if fail = '1' then
                        st <= REFUSE;
                    else
                        case what is
                            when W_BOOT =>
                                if sig_ok = '1' and bpb_ok = '1' then
                                    st <= CALC_FAT;
                                elsif sig_ok = '1' and part_ok = '1' and second = '0' then
                                    second <= '1';
                                    part   <= part_new;
                                    read_sector(part_new, W_BOOT);
                                elsif RAW and sig_ok = '0' and second = '0' then
                                    is_raw  <= '1';
                                    mounted <= '1';
                                    st <= DECODE;
                                else
                                    st <= REFUSE;
                                end if;
                            when W_DIR =>
                                st <= DIR_NEXT;
                            when W_FAT =>
                                if bad = '0' then runs(f) <= run; end if;
                                if bad = '1' or (eoc = '1' and f /= ROOT) then
                                    st <= REFUSE;
                                elsif eoc = '1' then  -- the end of the root folder
                                    mounted <= '1';
                                    st <= DECODE;
                                else
                                    st <= RUN_HIT;
                                end if;
                        end case;
                    end if;
            end case;
        end if;
    end process;
end architecture rtl;
