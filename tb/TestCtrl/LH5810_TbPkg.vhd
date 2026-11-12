-------------------------------------------------------------------------------
-- LH5810_TbPkg
--
-- Constants and helpers shared by the LH5810 test cases. The RS addresses
-- follow the operation table of the specification, section 3-4-1, for
-- CS2:CS0 = 011.
-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package LH5810_TbPkg is

  -- RS3:RS0 register addresses (17-bit AddressBusRecType address)
  constant RS_RESET_DIV : std_logic_vector(16 downto 0) := "00000000000000100";
  constant RS_U_READ    : std_logic_vector(16 downto 0) := "00000000000000101";
  constant RS_L_REG     : std_logic_vector(16 downto 0) := "00000000000000110";
  constant RS_F_REG     : std_logic_vector(16 downto 0) := "00000000000000111";
  constant RS_OPC_REG   : std_logic_vector(16 downto 0) := "00000000000001000";
  constant RS_G_REG     : std_logic_vector(16 downto 0) := "00000000000001001";
  constant RS_MSK_REG   : std_logic_vector(16 downto 0) := "00000000000001010";
  constant RS_IF_REG    : std_logic_vector(16 downto 0) := "00000000000001011";
  constant RS_DDA_REG   : std_logic_vector(16 downto 0) := "00000000000001100";
  constant RS_DDB_REG   : std_logic_vector(16 downto 0) := "00000000000001101";
  constant RS_OPA_REG   : std_logic_vector(16 downto 0) := "00000000000001110";
  constant RS_OPB_REG   : std_logic_vector(16 downto 0) := "00000000000001111";

  -- Extended RS value: only D0-D7 is set, the other signals stay inactive
  constant RS_D         : std_logic_vector(16 downto 0) := "00000000000000000";

  -- Test values
  constant VAL_A    : std_logic_vector(7 downto 0) := x"A5";
  constant VAL_B    : std_logic_vector(7 downto 0) := x"3C";
  constant VAL_C    : std_logic_vector(7 downto 0) := x"F0";
  constant VAL_HALF : std_logic_vector(7 downto 0) := x"0F";
  constant VAL_00   : std_logic_vector(7 downto 0) := x"00";
  constant VAL_FF   : std_logic_vector(7 downto 0) := x"FF";

  -- Expected value of a read at RS=1110 (PA) or RS=1111 (PB).
  -- The read returns the port pins, not the latch (spec 3-4-1). A bit in
  -- output mode (DDx=1) carries the latch value. A bit in input mode
  -- (DDx=0) carries the testbench pull-up, which reads as '1'.
  function PortPins(
    Latch : std_logic_vector(7 downto 0);
    Dir   : std_logic_vector(7 downto 0)
  ) return std_logic_vector;

end package LH5810_TbPkg;

package body LH5810_TbPkg is

  function PortPins(
    Latch : std_logic_vector(7 downto 0);
    Dir   : std_logic_vector(7 downto 0)
  ) return std_logic_vector is
  begin
    return (Latch and Dir) or (not Dir);
  end function PortPins;

end package body LH5810_TbPkg;
