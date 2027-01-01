-- SPDX-License-Identifier: GPL-3.0-or-later
-- The microSD interface on the 60-pin connector of the PC-1500. Specification:
-- doc/SPECIFICATION.md.
--
--   8000-9FFF  ME0  ROM, 16 KB in two banks, visible when PV = 0. PU chooses the bank
--                   (the CE-158 ROM is at the same addresses with PV = 1)
--   9000-97FF  ME1  LH5810 (LH5810_core), 16 registers, repeated
--   9800-9FFF  ME1  RAM, 2 KB
--
-- The card is in SPI mode behind sd_spi_port. clk is the FPGA clock (12.8 to
-- 50 MHz), PHI_OS the clock of the LH5810.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity microsd1500 is
    generic (
        ROM_ON  : boolean := true;                     -- false: no ROM (nano1500/rtl/cpm, ME0 is all RAM)
        IMAGES  : boolean := false                     -- true: the blocks are in the files A.IMG to D.IMG (sd_image_port)
    );
    port (
        clk     : in  std_logic;
        RESET   : in  std_logic;                       -- '1' = reset
        PHI_OS  : in  std_logic;
        AD      : in  std_logic_vector(15 downto 0);
        DI      : in  std_logic_vector(7 downto 0);
        DO      : out std_logic_vector(7 downto 0);
        DOE     : out std_logic;
        ME1     : in  std_logic;
        RW      : in  std_logic;                       -- '1' = read
        DME0    : in  std_logic;
        PV      : in  std_logic;
        PU      : in  std_logic;
        INT_O   : out std_logic;                       -- '1' = pull the INT line up
        -- microSD card
        sd_clk  : out std_logic;
        sd_cs_n : out std_logic;
        sd_mosi : out std_logic;
        sd_miso : in  std_logic                        -- needs a pull-up
    );
end entity;

architecture rtl of microsd1500 is
    type ram_t is array (0 to 2047) of std_logic_vector(7 downto 0);
    signal ram : ram_t;
    signal rom_d, ram_d, lh_do : std_logic_vector(7 downto 0);
    signal rom_sel, rom_sel_q, ram_sel, ram_sel_q, lh_oe, ncs2, cs1, lh_int_n : std_logic;
    signal phi_q : std_logic := '0';
    signal rom_a : std_logic_vector(13 downto 0);
    signal pa, pb, lh_pa_o, lh_pa_oe, lh_pb_o, lh_pb_oe, pc, rx : std_logic_vector(7 downto 0);
    signal pc_q : std_logic_vector(4 downto 0) := (others => '0');
    signal ready, crc_ok : std_logic;

    -- a component, so that a design without IMAGES does not need the file sd_image_port.vhd
    component sd_image_port is
        generic (RAW : boolean := true);
        port (
            clk     : in  std_logic;
            pb      : in  std_logic_vector(7 downto 0);
            pa      : out std_logic_vector(7 downto 0);
            pc      : in  std_logic_vector(3 downto 0);
            plain   : in  std_logic;
            ready   : out std_logic;
            crc_ok  : out std_logic;
            sd_cs_n : out std_logic;
            sd_sclk : out std_logic;
            sd_mosi : out std_logic;
            sd_miso : in  std_logic;
            status  : out std_logic_vector(5 downto 0)
        );
    end component;
begin
    rom_sel <= '1' when AD(15 downto 13) = "100" and ME1 = '0' and PV = '0' and DME0 = '1' and RW = '1' else '0';
    rom_a <= PU & AD(12 downto 0);
    g_rom : if ROM_ON generate
        u_rom : entity work.microsd1500_rom port map (clk => clk, A => rom_a, D => rom_d);
    end generate g_rom;
    g_no_rom : if not ROM_ON generate
        rom_d <= (others => '0');
    end generate g_no_rom;

    -- The RAM writes on the rising edge of PHI_OS, as the LH5810 takes its registers.
    ram_sel <= '1' when AD(15 downto 11) = "10011" and ME1 = '1' else '0';
    process (clk) begin
        if rising_edge(clk) then
            phi_q <= PHI_OS;
            if ram_sel = '1' and RW = '0' and PHI_OS = '1' and phi_q = '0' then
                ram(to_integer(unsigned(AD(10 downto 0)))) <= DI;
            end if;
            ram_d <= ram(to_integer(unsigned(AD(10 downto 0))));
            if ROM_ON then rom_sel_q <= rom_sel; else rom_sel_q <= '0'; end if;
            ram_sel_q <= ram_sel and RW;
            pc_q <= pc(4 downto 0);                    -- PC comes from the PHI_OS side
        end if;
    end process;

    -- LH5810: 9000-97FF in ME1
    ncs2 <= '0' when AD(15 downto 13) = "100" else '1';
    cs1  <= not AD(11);
    -- Every pin value is computed here: no tri-state and no pull-up.
    PIN : for i in 0 to 7 generate
        pa(i) <= lh_pa_o(i) when lh_pa_oe(i) = '1' else rx(i);
        pb(i) <= lh_pb_o(i) when lh_pb_oe(i) = '1' else '1';
    end generate;

    u_lh : entity work.LH5810_core
        port map (PHI_OS => PHI_OS, RESET => RESET,
                  PA_I => pa, PA_O => lh_pa_o, PA_OE => lh_pa_oe,
                  PB_I => pb, PB_O => lh_pb_o, PB_OE => lh_pb_oe, PC => pc,
                  P_PHI => '0', CS0 => AD(12), CS1 => cs1, nCS2 => ncs2,
                  RS => AD(3 downto 0), D_I => DI, D_O => lh_do, D_OE => lh_oe,
                  RW => RW, ME0 => '0', ME1 => ME1,
                  DME0 => open, DME1 => open, W0 => '0', W1 => '0', WAIT_OUT => open,
                  INT_OUT => lh_int_n, IRQ => ready,
                  CL0_I => '0', CL0_O => open, CL0_OE => open, SD0 => open,
                  CL1 => crc_ok, SD1 => '1', LC => '0');
    INT_O <= '1' when lh_int_n = '0' else '0';

    g_spi : if not IMAGES generate
        u_spi : entity work.sd_spi_port
            port map (clk => clk, pb => pb, pa => rx, pc => pc_q(3 downto 0), ready => ready, crc_ok => crc_ok,
                      sd_cs_n => sd_cs_n, sd_sclk => sd_clk, sd_mosi => sd_mosi, sd_miso => sd_miso);
    end generate g_spi;
    g_img : if IMAGES generate
        u_img : sd_image_port
            port map (clk => clk, pb => pb, pa => rx, pc => pc_q(3 downto 0), plain => pc_q(4), ready => ready, crc_ok => crc_ok,
                      sd_cs_n => sd_cs_n, sd_sclk => sd_clk, sd_mosi => sd_mosi, sd_miso => sd_miso,
                      status => open);
    end generate g_img;

    DO  <= rom_d when rom_sel_q = '1' else ram_d when ram_sel_q = '1' else lh_do;
    DOE <= rom_sel_q or ram_sel_q or lh_oe;
end architecture;
