-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : MC6845 / rtl
-- File                : components/rtl/MC6845.vhd
-- Purpose             : The Motorola MC6845 CRT controller for a digital screen: the
--                       registers, the refresh addresses and the cursor of the chip, with the
--                       timing of an HDMI mode in place of the CRT timing.
-- Source              : components/doc/6845.pdf, the Motorola datasheet
--
-- As on the chip:
--   * RS = '0' selects the 5-bit address register, RS = '1' the register it points to.
--   * R1, R6 and R9 give the columns, the rows and the scan lines of a row. R12 and R13 give
--     the first refresh address. MA counts on from row to row by R1 (datasheet, figure 18).
--   * R10 and R11 give the scan lines and the mode of the cursor, R14 and R15 its address.
--   * R14 and R15 can be read. The other registers are write only and read as 0.
--
-- Not as on the chip:
--   * HS, VS and the frame rate come from the generics, because an HDMI screen needs a standard
--     mode. R0, R2 to R5 and R7 (sync timing) and R8 (interlace) have no effect.
--   * A cell is 8 dots wide. A dot is 2 pixels wide, or 4 with WIDE = '1' (on a board, this is
--     the divider in front of the CLK pin). Each scan line is shown twice. What does not
--     fit in H_ACTIVE x V_ACTIVE is cut off.
--   * There is no light pen: no LPSTB pin, and R16 and R17 read 0.
--   * New register values take effect together, at the next vertical blanking.
--   * RESET does not stop the counters, or the screen would lose its synchronization. vrst
--     does that. As on the chip, RESET does not change the registers, but see RESET_CURSOR_OFF.
--   * The registers have start values: 80 x 25 cells of 11 scan lines, cursor off.
--   * clk is a new port. The pin E is the enable E_EN: a one-clk pulse at the edge of E that
--     takes the data of a write. DO and DOE follow CSn, RS and RWn one clk later, without E.
--   * D is split into DI, DO and DOE ('1' = the chip drives the bus). No tri-state.
--   * HDE, DOT and FRAME are new ports. MON_R1, MON_R10 and MON_CURSOR are for testbenches.
--
-- The video outputs belong to the same vclk period. They are logic behind registers, so the
-- user must register them, or use them as the address of a synchronous memory.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity MC6845 is
    generic (
        H_ACTIVE : positive := 1280;                       -- HDMI mode, in pixels and lines
        H_FRONT  : positive := 110;
        H_SYNC   : positive := 40;
        H_BACK   : positive := 220;
        V_ACTIVE : positive := 720;
        V_FRONT  : positive := 5;
        V_SYNC   : positive := 5;
        V_BACK   : positive := 20;
        HS_POL   : std_logic := '1';                       -- level of an active sync
        VS_POL   : std_logic := '1';
        Y0       : natural := 85;                          -- first line of the text
        BLINK_BIT : natural range 0 to 3 := 3;             -- frame counter bit of the fast blink: 3 = 1/16 of the frame rate
        RESET_CURSOR_OFF : boolean := false                -- true: RESET turns the cursor off (R10 = 20H)
    );
    port (
        -- bus side
        clk     : in  std_logic;
        RESET   : in  std_logic;                           -- '1' = reset (the pin is active low)
        CSn     : in  std_logic;
        RS      : in  std_logic;
        RWn     : in  std_logic;                           -- '1' = read
        E_EN    : in  std_logic;
        DI      : in  std_logic_vector(7 downto 0);
        DO      : out std_logic_vector(7 downto 0);
        DOE     : out std_logic;
        -- video side
        vclk    : in  std_logic;                           -- pixel clock
        vrst    : in  std_logic;                           -- '1' = start the frame again, synchronous
        WIDE    : in  std_logic;                           -- clk domain, taken with the registers
        MA      : out std_logic_vector(13 downto 0);       -- refresh address
        RA      : out std_logic_vector(4 downto 0);        -- scan line of the row
        DOT     : out std_logic_vector(2 downto 0);        -- dot of the cell, 0 = left
        DE      : out std_logic;                           -- a cell is shown (display enable of the chip)
        CURSOR  : out std_logic;
        HS      : out std_logic;
        VS      : out std_logic;
        HDE     : out std_logic;                           -- active area of the HDMI mode
        FRAME   : out std_logic;                           -- one vclk a frame, at the start of the vertical blanking
        -- registers, clk domain
        MON_R1     : out std_logic_vector(7 downto 0);
        MON_R10    : out std_logic_vector(6 downto 0);
        MON_CURSOR : out std_logic_vector(13 downto 0)
    );
end entity MC6845;

architecture rtl of MC6845 is
    constant H_TOTAL : natural := H_ACTIVE + H_FRONT + H_SYNC + H_BACK;
    constant V_TOTAL : natural := V_ACTIVE + V_FRONT + V_SYNC + V_BACK;

    type regs_t is record
        wide   : std_logic;
        r1     : std_logic_vector(7 downto 0);
        r6     : std_logic_vector(6 downto 0);
        r9     : std_logic_vector(4 downto 0);
        r10    : std_logic_vector(6 downto 0);
        r11    : std_logic_vector(4 downto 0);
        start  : std_logic_vector(13 downto 0);            -- R12, R13
        cursor : std_logic_vector(13 downto 0);            -- R14, R15
    end record;
    constant REGS0 : regs_t := ('0', x"50", "0011001", "01010", "0100000", "00000",
                                (others => '0'), (others => '0'));

    -- bus side
    signal idx : unsigned(4 downto 0) := (others => '0');  -- address register
    signal r1  : std_logic_vector(7 downto 0) := REGS0.r1;
    signal r6  : std_logic_vector(6 downto 0) := REGS0.r6;
    signal r9  : std_logic_vector(4 downto 0) := REGS0.r9;
    signal r10 : std_logic_vector(6 downto 0) := REGS0.r10;
    signal r11 : std_logic_vector(4 downto 0) := REGS0.r11;
    signal r12, r14 : std_logic_vector(5 downto 0) := (others => '0');
    signal r13, r15 : std_logic_vector(7 downto 0) := (others => '0');

    -- video side
    signal sync1, sync2, regs : regs_t := REGS0;
    signal x : natural range 0 to H_TOTAL - 1 := 0;
    signal y : natural range 0 to V_TOTAL - 1 := 0;
    signal in_x, in_y : std_logic := '0';
    signal dot_c : natural range 0 to 7 := 0;
    signal sub   : natural range 0 to 3 := 0;              -- pixel of the dot
    signal col   : natural range 0 to 255 := 0;
    signal row   : natural range 0 to 127 := 0;
    signal line  : unsigned(4 downto 0) := (others => '0');
    signal twice : std_logic := '0';                       -- second copy of the scan line
    signal base  : unsigned(13 downto 0) := (others => '0');  -- refresh address of the row
    signal addr  : unsigned(13 downto 0);
    signal frames : unsigned(4 downto 0) := (others => '0');
begin
    -- registers ------------------------------------------------------------------
    process (clk) begin
        if rising_edge(clk) then
            if CSn = '0' and RWn = '0' and E_EN = '1' then
                if RS = '0' then
                    idx <= unsigned(DI(4 downto 0));
                else
                    case to_integer(idx) is
                        when 1  => r1  <= DI;
                        when 6  => r6  <= DI(6 downto 0);
                        when 9  => r9  <= DI(4 downto 0);
                        when 10 => r10 <= DI(6 downto 0);
                        when 11 => r11 <= DI(4 downto 0);
                        when 12 => r12 <= DI(5 downto 0);
                        when 13 => r13 <= DI;
                        when 14 => r14 <= DI(5 downto 0);
                        when 15 => r15 <= DI;
                        when others => null;               -- R0, R2 to R5, R7, R8: see the header
                    end case;
                end if;
            end if;
            DO <= (others => '0');
            if RS = '1' then
                case to_integer(idx) is
                    when 14 => DO <= "00" & r14;
                    when 15 => DO <= r15;
                    when others => null;
                end case;
            end if;
            DOE <= not CSn and RWn;
            if RESET = '1' and RESET_CURSOR_OFF then r10 <= REGS0.r10; end if;
        end if;
    end process;
    MON_R1     <= r1;
    MON_R10    <= r10;
    MON_CURSOR <= r14 & r15;

    -- counters -------------------------------------------------------------------
    timing : process (vclk)
        variable last_sub : natural range 0 to 3;
    begin
        if rising_edge(vclk) then
            FRAME <= '0';
            sync1 <= (WIDE, r1, r6, r9, r10, r11, r12 & r13, r14 & r15);
            sync2 <= sync1;

            if x = H_TOTAL - 1 then
                x <= 0;
                if y = V_TOTAL - 1 then y <= 0; else y <= y + 1; end if;
                -- vertical cell counters, for the next line
                if (y + 1 = Y0) or (Y0 = 0 and y = V_TOTAL - 1) then
                    if unsigned(regs.r6) /= 0 then in_y <= '1'; end if;
                    row <= 0; line <= (others => '0'); twice <= '0'; base <= unsigned(regs.start);
                elsif y = V_TOTAL - 1 then
                    in_y <= '0';
                elsif in_y = '1' then
                    if twice = '0' then
                        twice <= '1';
                    else
                        twice <= '0';
                        if line >= unsigned(regs.r9) then
                            line <= (others => '0');
                            base <= base + resize(unsigned(regs.r1), 14);
                            if row + 1 >= to_integer(unsigned(regs.r6)) then in_y <= '0';
                            else row <= row + 1; end if;
                        else
                            line <= line + 1;
                        end if;
                    end if;
                end if;
                if y = V_ACTIVE - 1 then
                    FRAME <= '1'; frames <= frames + 1; regs <= sync2;
                end if;
            else
                x <= x + 1;
            end if;

            -- horizontal cell counters: in_x is high while x is in the text
            if regs.wide = '1' then last_sub := 3; else last_sub := 1; end if;
            if x = H_TOTAL - 1 then
                if unsigned(regs.r1) /= 0 then in_x <= '1'; end if;
                col <= 0; dot_c <= 0; sub <= 0;
            elsif x = H_ACTIVE - 1 then
                in_x <= '0';
            elsif in_x = '1' then
                if sub >= last_sub then
                    sub <= 0;
                    if dot_c = 7 then
                        dot_c <= 0;
                        if col + 1 >= to_integer(unsigned(regs.r1)) then in_x <= '0';
                        else col <= col + 1; end if;
                    else
                        dot_c <= dot_c + 1;
                    end if;
                else
                    sub <= sub + 1;
                end if;
            end if;

            if vrst = '1' then x <= 0; y <= 0; in_x <= '0'; in_y <= '0'; end if;
        end if;
    end process;

    -- outputs --------------------------------------------------------------------
    addr <= base + to_unsigned(col, 14);
    MA   <= std_logic_vector(addr);
    RA   <= std_logic_vector(line);
    DOT  <= std_logic_vector(to_unsigned(dot_c, 3));
    DE   <= in_x and in_y;
    HDE  <= '1' when x < H_ACTIVE and y < V_ACTIVE else '0';
    HS   <= HS_POL when x >= H_ACTIVE + H_FRONT and x < H_ACTIVE + H_FRONT + H_SYNC else not HS_POL;
    VS   <= VS_POL when y >= V_ACTIVE + V_FRONT and y < V_ACTIVE + V_FRONT + V_SYNC else not VS_POL;
    -- R10 bits 6 and 5: 00 steady, 01 no cursor, 10 and 11 blink (datasheet, table 4)
    CURSOR <= '1' when in_x = '1' and in_y = '1' and addr = unsigned(regs.cursor)
                       and line >= unsigned(regs.r10(4 downto 0)) and line <= unsigned(regs.r11)
                       and (regs.r10(6 downto 5) = "00"
                            or (regs.r10(6 downto 5) = "10" and frames(BLINK_BIT) = '0')
                            or (regs.r10(6 downto 5) = "11" and frames(BLINK_BIT + 1) = '0')) else '0';
end architecture rtl;
