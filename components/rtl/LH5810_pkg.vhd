-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Package : LH5810_PKG
-- File    : components/rtl/LH5810_pkg.vhd
-- Purpose : Constants of the Sharp LH5810/LH5811 I/O port controller for the
--           testbenches and the system code: register select codes, the clock
--           divider codes of the G register, the MSK interrupt mask bit numbers
--           and the datasheet AC/DC characteristics.
-- Source  : components/doc/lh5810.pdf (section 3-5-3), components/doc/LH5810_specification.md
--
-- Constants only: no logic, nothing to synthesise. The AC timings are datasheet
-- limits in nanoseconds, for testbench checks; the RTL does not use them.
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- ============================================================
-- Package: LH5810 constants for use by testbenches / SoC code
-- ============================================================
package LH5810_PKG is

    -- Register select codes (RS3 downto RS0)
    constant RS_RESET_DIV   : std_logic_vector(3 downto 0) := "0100";  -- 0x4 reset divider
    constant RS_U_READ      : std_logic_vector(3 downto 0) := "0101";  -- 0x5 read U (serial rx)
    constant RS_L_REG       : std_logic_vector(3 downto 0) := "0110";  -- 0x6 write L → start TX
    constant RS_F_REG       : std_logic_vector(3 downto 0) := "0111";  -- 0x7 F register
    constant RS_OPC_REG     : std_logic_vector(3 downto 0) := "1000";  -- 0x8 OPC register
    constant RS_G_REG       : std_logic_vector(3 downto 0) := "1001";  -- 0x9 G register
    constant RS_MSK_REG     : std_logic_vector(3 downto 0) := "1010";  -- 0xA MSK register
    constant RS_IF_REG      : std_logic_vector(3 downto 0) := "1011";  -- 0xB IF register
    constant RS_DDA_REG     : std_logic_vector(3 downto 0) := "1100";  -- 0xC DDA register
    constant RS_DDB_REG     : std_logic_vector(3 downto 0) := "1101";  -- 0xD DDB register
    constant RS_OPA_REG     : std_logic_vector(3 downto 0) := "1110";  -- 0xE OPA register
    constant RS_OPB_REG     : std_logic_vector(3 downto 0) := "1111";  -- 0xF OPB register

    -- G register: clock rate divider (G2:G0)
    constant G_CLK_DIV1    : std_logic_vector(2 downto 0) := "000";  -- ÷1
    constant G_CLK_DIV2    : std_logic_vector(2 downto 0) := "001";  -- ÷2
    constant G_CLK_DIV128  : std_logic_vector(2 downto 0) := "010";  -- ÷128
    constant G_CLK_DIV256  : std_logic_vector(2 downto 0) := "011";  -- ÷256
    constant G_CLK_DIV512  : std_logic_vector(2 downto 0) := "100";  -- ÷512
    constant G_CLK_DIV1024 : std_logic_vector(2 downto 0) := "101";  -- ÷1024
    constant G_CLK_DIV2048 : std_logic_vector(2 downto 0) := "110";  -- ÷2048
    constant G_CLK_DIV4096 : std_logic_vector(2 downto 0) := "111";  -- ÷4096

    -- MSK register interrupt mask bits
    constant MSK_IRQ_BIT   : integer := 0;
    constant MSK_PB7_BIT   : integer := 1;
    constant MSK_RD_BIT    : integer := 2;
    constant MSK_TD_BIT    : integer := 3;

    -- AC timing constants (from section 3-5-3, table ③-2)
    -- All in nanoseconds
    constant tD_CS_MAX     : integer := 230;   -- CS0,CS1,/CS2,RS0-3 propagation delay max
    constant tF_CS_MIN     : integer := 80;    -- CS fall time min
    constant tD_ME_MAX     : integer := 240;   -- ME0,ME1 prop delay max
    constant tWS_WAIT_MIN  : integer := 150;   -- WAIT setup min
    constant tWF_WAIT_MAX  : integer := 200;   -- WAIT fall max
    constant tD_D_IN_MAX   : integer := 500;   -- D0-D7 input prop delay max
    constant tS_D_OUT      : integer := 200;   -- D0-D7 output setup min
    constant tRC_PHI_OS    : integer := 500;   -- ΦOS minimum cycle time
    constant tD_DME0_MAX   : integer := 120;   -- DME0 prop delay max
    constant tD_DME1_MAX   : integer := 120;   -- DME1 fall max
    constant tS_SD0_MIN    : integer := 100;   -- SD0/SD1 setup time min
    constant tH_SD0_MIN    : integer := 50;    -- SD0/SD1 hold time min

    -- DC characteristics (section 3-5-3 ③-1)
    -- VIL max: 0.8 V,  VIH min: 2.4 V
    -- VOL max: 0.4 V (IOL=1.6mA), VOH min: 2.4 V (IOH=0.4mA)
    -- VOH2 min (PA,CL0,SD0): 1.5 V (IOH=1.5mA)
    -- Normal power: Icca typ=0.4mA max=0.9mA @ ΦOS=2MHz
    -- Standby power: Iccb max=5µA @ ΦOS=0V

end package LH5810_PKG;
