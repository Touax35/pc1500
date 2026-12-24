-- SPDX-License-Identifier: GPL-3.0-or-later
-- The TRAMsoft Parallel/Floppy Interface, digital part, on the 60-pin connector of the PC-1500.
-- Plan and rules: TRAMsoft SPECIFICATION.md (HW-5 to HW-17). The C model is sail5801/src/c/tram.c.
--
--   8000-9FFF  ME0  ROM, visible when PV = 0 (the CE-158 ROM is at the same addresses with PV = 1)
--   9000-900F  ME1  LH5811 (LH5810_core), RS3:0 = AD3:0, mirrored through 97FF while AD4 = 0
--   9010-9013  ME1  TRAMCTL (AD4 = 1), mirrored through 97FF
--   9800-9FFF  ME1  2 KB RAM
-- The data bus is split into DI, DO and DOE. Port pin values are computed here as logic: no
-- tri-state and no pull-up. A pin that the chip does not drive takes the level of PA_EXT, PB_EXT.
-- INT is not connected (decision Q4), so there is no INT output.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TRAM is
    generic (
        RESET_CYCLES : natural := 13000;
        RS0_CYCLES   : natural := 1300
    );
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
        -- the ports and the control lines, as pins
        PA_EXT  : in  std_logic_vector(7 downto 0) := (others => '0');
        PB_EXT  : in  std_logic_vector(7 downto 0) := (others => '0');
        CA1_I   : in  std_logic := '0';
        CA2_I   : in  std_logic := '0';
        CB1_I   : in  std_logic := '0';
        CB2_I   : in  std_logic := '0';
        PA_PIN  : out std_logic_vector(7 downto 0);
        PB_PIN  : out std_logic_vector(7 downto 0);
        PC_PIN  : out std_logic_vector(7 downto 0);
        CA2_O   : out std_logic;
        CA2_OE  : out std_logic;
        CB2_O   : out std_logic;
        CB2_OE  : out std_logic;
        HOLD    : out std_logic;                       -- RS0 and RS1 held low after reset
        RS0_LOW : out std_logic                        -- printer reset pulse
    );
end entity;

architecture rtl of TRAM is
    signal rom_d, ram_d, lh_do, ctl_do : std_logic_vector(7 downto 0);
    signal rom_sel, rom_sel_q, ram_sel, ram_sel_q, lh_oe, ctl_oe : std_logic;
    signal io_win, lh_sel, ctl_sel, ncs2, cs0 : std_logic;
    signal lh_pa_o, lh_pa_oe, lh_pb_o, lh_pb_oe, pc, pa, pb : std_logic_vector(7 downto 0);
    signal opa_rd, opa_wr, opb_rd, opb_wr : std_logic;
    type ram_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    signal ram : ram_t := (others => (others => '0'));
begin
    -- ROM: ME0, PV = 0, AD15..13 = 100
    rom_sel <= AD(15) and (not AD(14)) and (not AD(13)) and (not ME1) and (not PV) and DME0;
    u_rom : entity work.TRAM_rom port map (clk => clk, A => AD(12 downto 0), D => rom_d);

    -- ME1 window 9000-97FF holds the LH5811 (AD4 = 0) and TRAMCTL (AD4 = 1). 9800-9FFF is RAM.
    io_win  <= ME1 and AD(15) and (not AD(14)) and (not AD(13)) and AD(12) and (not AD(11));
    lh_sel  <= io_win and not AD(4);
    ctl_sel <= io_win and AD(4);
    ram_sel <= ME1 and AD(15) and (not AD(14)) and (not AD(13)) and AD(12) and AD(11);

    -- The LH5811 chip select: CS0 = not AD13 (one inverter), CS1 = AD12, nCS2 = not (AD15 and not AD14),
    -- and the glue gates that keep AD11 and AD4 low.
    cs0  <= (not AD(13)) and (not AD(11)) and (not AD(4));
    ncs2 <= not (AD(15) and not AD(14));

    PIN : for i in 0 to 7 generate
        pa(i) <= lh_pa_o(i) when lh_pa_oe(i) = '1' else PA_EXT(i);
        pb(i) <= lh_pb_o(i) when lh_pb_oe(i) = '1' else PB_EXT(i);
    end generate;
    PA_PIN <= pa; PB_PIN <= pb; PC_PIN <= pc;

    u_lh : entity work.LH5810_core
        port map (PHI_OS => PHI_OS, RESET => RESET,
                  PA_I => pa, PA_O => lh_pa_o, PA_OE => lh_pa_oe,
                  PB_I => pb, PB_O => lh_pb_o, PB_OE => lh_pb_oe, PC => pc,
                  P_PHI => '0', CS0 => cs0, CS1 => AD(12), nCS2 => ncs2,
                  RS => AD(3 downto 0), D_I => DI, D_O => lh_do, D_OE => lh_oe,
                  RW => RW, ME0 => '0', ME1 => ME1,
                  DME0 => open, DME1 => open, W0 => '0', W1 => '0', WAIT_OUT => open,
                  INT_OUT => open, IRQ => '0',
                  CL0_I => '0', CL0_O => open, CL0_OE => open, SD0 => open,
                  CL1 => '0', SD1 => '0', LC => '0');

    -- accesses of the data registers, for TRAMCTL
    opa_rd <= lh_sel and RW when AD(3 downto 0) = "1110" else '0';
    opa_wr <= lh_sel and (not RW) when AD(3 downto 0) = "1110" else '0';
    opb_rd <= lh_sel and RW when AD(3 downto 0) = "1111" else '0';
    opb_wr <= lh_sel and (not RW) when AD(3 downto 0) = "1111" else '0';

    u_ctl : entity work.TRAMCTL
        generic map (RESET_CYCLES => RESET_CYCLES, RS0_CYCLES => RS0_CYCLES)
        port map (PHI_OS => PHI_OS, RESET => RESET, CTL_SEL => ctl_sel, RS => AD(1 downto 0), RW => RW,
                  DI => DI, DO => ctl_do, DOE => ctl_oe,
                  OPA_RD => opa_rd, OPA_WR => opa_wr, OPB_RD => opb_rd, OPB_WR => opb_wr,
                  CA1_I => CA1_I, CA2_I => CA2_I, CB1_I => CB1_I, CB2_I => CB2_I,
                  CA2_O => CA2_O, CA2_OE => CA2_OE, CB2_O => CB2_O, CB2_OE => CB2_OE,
                  HOLD => HOLD, RS0_LOW => RS0_LOW);

    -- RAM, synchronous read like the ROM
    process (clk) begin
        if rising_edge(clk) then
            if ram_sel = '1' and RW = '0' then ram(to_integer(unsigned(AD(10 downto 0)))) <= DI; end if;
            ram_d <= ram(to_integer(unsigned(AD(10 downto 0))));
            rom_sel_q <= rom_sel;
            ram_sel_q <= ram_sel and RW;
        end if;
    end process;

    DO  <= rom_d when rom_sel_q = '1' else
           ram_d when ram_sel_q = '1' else
           ctl_do when ctl_oe = '1' else
           lh_do;
    DOE <= rom_sel_q or ram_sel_q or ctl_oe or lh_oe;
end architecture;
