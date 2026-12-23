-- SPDX-License-Identifier: GPL-3.0-or-later
-- The Sharp CE-150 color graphic printer and cassette interface, digital part, on the 60-pin
-- connector of the PC-1500. Phase 1: ROM and I/O chip. The plotter and the cassette are
-- added in later phases. Facts and status: doc/CE150_connections.md, PLAN.md.
--
--   A000-BFFF  ME0  ROM, visible when PV = 0 (the CE-158 ROM is at 8000-9FFF with PV = 1)
--   B008-B00F  ME1  LH5811 (LH5810_core): CS0 = AD13, CS1 = AD12, nCS2 = not (AD15 and not AD14),
--                   RS3:0 = AD3:0. The chip mirrors over B000-BFFF (inferred, see the doc).
--   Port pin values are computed here as logic: no tri-state, no pull-up model. A pin that the
--   chip does not drive takes the level of its input port (PA_EXT, PB_EXT, the plotter, LOWBAT).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity CE150 is
    port (
        clk     : in  std_logic;
        RESET   : in  std_logic;                       -- '1' = power-on reset
        PHI_OS  : in  std_logic;
        AD      : in  std_logic_vector(15 downto 0);
        DI      : in  std_logic_vector(7 downto 0);
        DO      : out std_logic_vector(7 downto 0);
        DOE     : out std_logic;
        ME1     : in  std_logic;
        RW      : in  std_logic;                       -- '1' = read
        DME0    : in  std_logic;
        PV      : in  std_logic;
        INT_I   : in  std_logic;
        INT_O   : out std_logic;                       -- '1' = pull the INT line up
        -- LH5811 pins that the mechanics and the host use
        PA_EXT  : in  std_logic_vector(7 downto 0) := (others => '1');
        PB_EXT  : in  std_logic_vector(7 downto 0) := (others => '1');   -- bits 7 and 6 are ignored: see FEED_KEY, LOWBAT
        FEED_KEY : in std_logic := '0';                -- '1' = paper feed key pressed (PB7 is high, 10K pull-down when released)
        PRINT_SW : in std_logic := '1';                -- PRINT switch: '1' = P side (PA5 high), '0' = dot side (PA5 low)
        LOWBAT  : in  std_logic := '0';                -- '1' = battery low (PB6, high level = low battery)
        PA_PIN  : out std_logic_vector(7 downto 0);    -- pin values
        PB_PIN  : out std_logic_vector(7 downto 0);
        PC_PIN  : out std_logic_vector(7 downto 0);
        -- plotter, for the host link
        X_POS   : out signed(15 downto 0);
        Y_POS   : out signed(15 downto 0);
        X_STEP  : out std_logic;
        X_DIR   : out std_logic;
        Y_STEP  : out std_logic;
        Y_DIR   : out std_logic;
        HOME    : out std_logic;                       -- plotter home sensor (PB2)
        PEN     : out std_logic;                       -- '1' = pen down
        COLOR   : out std_logic_vector(1 downto 0)
    );
end entity;

architecture rtl of CE150 is
    signal rom_d, lh_do : std_logic_vector(7 downto 0);
    signal rom_sel, rom_sel_q, lh_oe : std_logic;
    signal lh_pa_o, lh_pa_oe, lh_pb_o, lh_pb_oe, pc : std_logic_vector(7 downto 0);
    signal pa, pb, pa_in, pb_in : std_logic_vector(7 downto 0);
    signal lh_int_n, ncs2 : std_logic;

    signal home_i : std_logic;
    signal pb_q : std_logic_vector(1 downto 0) := "00";
    signal pen_s : std_logic := '0';

begin
    rom_sel <= AD(15) and (not AD(14)) and AD(13) and (not ME1) and (not PV) and DME0;
    u_rom : entity work.CE150_rom port map (clk => clk, A => AD(12 downto 0), D => rom_d);

    ncs2 <= not (AD(15) and not AD(14));
    -- Inputs of PB: PB2 is the home sensor of the plotter, PB6 the battery detector.
    -- The others come from the ports. Every pin value is computed here: the LH5811 output
    -- when its direction bit is 1, else the input. No pull-up and no tri-state.
    -- PB7 is the paper feed key: 10K pull-down, the key connects it to the supply (pressed = 1).
    -- A rising edge sets IF1 of the LH5811 (LH5810_core does that when DDB7 = 0).
    -- PA5 is the PRINT switch (service manual CE-150, circuit diagram): 1 in the P position.
    pa_in <= PA_EXT(7 downto 6) & PRINT_SW & PA_EXT(4 downto 0);
    pb_in <= FEED_KEY & LOWBAT & PB_EXT(5 downto 3) & home_i & PB_EXT(1 downto 0);
    u_plot : entity work.CE150_plotter
        port map (clk => clk, RESET => RESET, PC => pc, HOME   => home_i, COLOR => COLOR,
                  X_POS => X_POS, Y_POS => Y_POS, X_STEP => X_STEP, X_DIR => X_DIR,
                  Y_STEP => Y_STEP, Y_DIR => Y_DIR);
    PIN : for i in 0 to 7 generate
        pa(i) <= lh_pa_o(i) when lh_pa_oe(i) = '1' else pa_in(i);
        pb(i) <= lh_pb_o(i) when lh_pb_oe(i) = '1' else pb_in(i);
    end generate;
    PA_PIN <= pa; PB_PIN <= pb; PC_PIN <= pc;

    u_lh : entity work.LH5810_core
        port map (PHI_OS => PHI_OS, RESET => RESET,
                  PA_I => pa, PA_O => lh_pa_o, PA_OE => lh_pa_oe,
                  PB_I => pb, PB_O => lh_pb_o, PB_OE => lh_pb_oe, PC => pc,
                  P_PHI => '0', CS0 => AD(13), CS1 => AD(12), nCS2 => ncs2,
                  RS => AD(3 downto 0), D_I => DI, D_O => lh_do, D_OE => lh_oe,
                  RW => RW, ME0 => '0', ME1 => ME1,
                  DME0 => open, DME1 => open, W0 => '0', W1 => '0', WAIT_OUT => open,
                  INT_OUT => lh_int_n, IRQ => '0',
                  CL0_I => '0', CL0_O => open, CL0_OE => open, SD0 => open,
                  CL1 => '0', SD1 => '0', LC => '0');
    INT_O <= '1' when lh_int_n = '0' else '0';

    -- Pen. The ROM pulses PB1 to lower the pen and PB0 to raise it (AB14H). The model keeps the
    -- state of the last pulse. The color comes from the plotter (the revolver).
    process (clk) begin
        if rising_edge(clk) then
            pb_q <= pb(1 downto 0);
            if RESET = '1' then pen_s <= '0';
            else
                if pb(1) = '1' and pb_q(1) = '0' then pen_s <= '1';
                elsif pb(0) = '1' and pb_q(0) = '0' then pen_s <= '0'; end if;
            end if;
        end if;
    end process;
    HOME <= home_i;
    PEN <= pen_s;

    -- The ROM read is one clk late: keep the select one clk, as the data.
    process (clk) begin
        if rising_edge(clk) then rom_sel_q <= rom_sel; end if;
    end process;

    DO  <= rom_d when rom_sel_q = '1' else lh_do;
    DOE <= rom_sel_q or lh_oe;
end architecture;
