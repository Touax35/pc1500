-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- LH5810_TbPkg
--
-- Constants and helpers shared by the LH5810 test cases. The RS addresses
-- follow the operation table of the specification, section 3-4-1, for
-- CS2:CS0 = 011.
--
-- The pin helpers drive the transaction interface of vcLH5810Pins. The
-- selector values must match the GET_*, SEND_* constants in that VC.
-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library osvvm;
context osvvm.OsvvmContext;
library osvvm_common;
context osvvm_common.OsvvmCommonContext;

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

  -- vcCPUbus model option: hold an access while WAIT is high (boolean)
  constant OPT_HONOUR_WAIT : integer := 1;
  -- vcCPUbus model option: CS0, CS1, /CS2 and ME0 levels of an access
  -- (integer, bits 0 CS0, 1 CS1, 2 /CS2, 3 ME0). OPT_SELECT_ON = selected.
  constant OPT_SELECT      : integer := 2;
  constant OPT_SELECT_ON   : integer := 11;

  -- Random seed name for a section: the base name when seed = 0 (the
  -- default regression), else the base name with the seed appended.
  function seed_name(base : string; seed : integer) return string;

  -- Test values
  constant VAL_A    : std_logic_vector(7 downto 0) := x"A5";
  constant VAL_B    : std_logic_vector(7 downto 0) := x"3C";
  constant VAL_C    : std_logic_vector(7 downto 0) := x"F0";
  constant VAL_HALF : std_logic_vector(7 downto 0) := x"0F";
  constant VAL_00   : std_logic_vector(7 downto 0) := x"00";
  constant VAL_FF   : std_logic_vector(7 downto 0) := x"FF";

  -- Pin selectors for PinGet and PinCheck (GET_* in vcLH5810Pins)
  constant PIN_D       : integer := 0;
  constant PIN_PA      : integer := 1;
  constant PIN_PB      : integer := 2;
  constant PIN_PC      : integer := 3;
  constant PIN_SD0     : integer := 4;
  constant PIN_CL0     : integer := 5;
  constant PIN_P_PHI   : integer := 6;
  constant PIN_INT     : integer := 7;

  -- Monitor queries for QueryCount (GET_* in vcLH5810Pins)
  constant Q_PHI_VIOL    : integer := 8;
  constant Q_CL0_TOGGLES : integer := 9;
  constant Q_CL0_LAST_NS : integer := 10;

  -- Drive and control targets for PinDrive and PinControl (SEND_* in vcLH5810Pins)
  constant DRV_IRQ      : integer := 0;
  constant DRV_PA_PULL  : integer := 1;
  constant DRV_PB_PULL  : integer := 2;
  constant CTRL_MON_PHI : integer := 3;
  constant CTRL_CLEAR   : integer := 4;
  constant CTRL_SAMPLE  : integer := 5;
  constant CTRL_RESET   : integer := 6;   -- Value = ΦOS cycles to hold RESET
  constant CTRL_CL0_HALF : integer := 7;  -- Value = half period of the CL0 source, ns
  constant CTRL_CL0_EN   : integer := 8;  -- Value = 1 drives CL0 from the source, 0 releases it

  -- Expected value of a read at RS=1110 (PA) or RS=1111 (PB).
  -- The read returns the port pins, not the latch (spec 3-4-1). A bit in
  -- output mode (DDx=1) carries the latch value. A bit in input mode
  -- (DDx=0) carries the testbench pull-up, which reads as '1'.
  function PortPins(
    Latch : std_logic_vector(7 downto 0);
    Dir   : std_logic_vector(7 downto 0)
  ) return std_logic_vector;

  -- Non-negative integer as a w-bit std_logic_vector (LSB in bit 0)
  function IntToSlv(v : integer; w : positive) return std_logic_vector;

  -- Port levels expected on the pins of a port (Port A or B).
  -- Bit i = Latch(i) where Dir(i)=1 (output), else the external level Ext(i).
  function PortExpect(
    Dir, Latch, Ext : std_logic_vector(7 downto 0)
  ) return std_logic_vector;

  -- External drive for a port: 'Z' on output bits (the DUT drives them),
  -- Ext(i) on input bits.
  function PullDrive(
    Dir, Ext : std_logic_vector(7 downto 0)
  ) return std_logic_vector;

  -- Write DDR and OPR, drive the external level, then check the pins
  -- (raw values, so 'Z' and 'X' are caught).
  procedure CheckPort(
    constant id      : in    AlertLogIDType;
    signal   CPURec  : inout AddressBusRecType;
    signal   PinsRec : inout StreamRecType;
    constant RsDir   : in    std_logic_vector(16 downto 0);
    constant RsLatch : in    std_logic_vector(16 downto 0);
    constant PinSel  : in    integer;
    constant PullSel : in    integer;
    constant Dir     : in    std_logic_vector(7 downto 0);
    constant Latch   : in    std_logic_vector(7 downto 0);
    constant Ext     : in    std_logic_vector(7 downto 0);
    constant msg     : in    string
  );

  -- Read a pin. Value keeps the raw level ('H', 'Z' are kept).
  procedure PinGet(
    signal   PinsRec : inout StreamRecType;
    constant Pin     : in    integer;
    variable Value   : out   std_logic_vector(7 downto 0)
  );

  -- Read a pin with to_x01 and check it against Expected.
  procedure PinCheck(
    constant id       : in AlertLogIDType;
    signal   PinsRec  : inout StreamRecType;
    constant Pin      : in integer;
    constant Expected : in std_logic_vector(7 downto 0);
    constant msg      : in string
  );

  -- Read a monitor count (Q_* selector).
  procedure QueryCount(
    signal   PinsRec : inout StreamRecType;
    constant Query   : in    integer;
    variable Value   : out   integer
  );

  -- Drive an external input (DRV_* selector) with an 8-bit value.
  procedure PinDrive(
    signal   PinsRec : inout StreamRecType;
    constant Target  : in    integer;
    constant Value   : in    std_logic_vector(7 downto 0)
  );

  -- Monitor control (CTRL_* selector): Value is the 32-bit argument.
  procedure PinControl(
    signal   PinsRec : inout StreamRecType;
    constant Control : in    integer;
    constant Value   : in    integer
  );

end package LH5810_TbPkg;

package body LH5810_TbPkg is

  function seed_name(base : string; seed : integer) return string is
  begin
    if seed = 0 then
      return base;
    end if;
    return base & "_" & integer'image(seed);
  end function seed_name;


  function PortPins(
    Latch : std_logic_vector(7 downto 0);
    Dir   : std_logic_vector(7 downto 0)
  ) return std_logic_vector is
  begin
    return (Latch and Dir) or (not Dir);
  end function PortPins;

  function PortExpect(
    Dir, Latch, Ext : std_logic_vector(7 downto 0)
  ) return std_logic_vector is
    variable r : std_logic_vector(7 downto 0);
  begin
    for i in 0 to 7 loop
      if Dir(i) = '1' then
        r(i) := Latch(i);
      else
        r(i) := Ext(i);
      end if;
    end loop;
    return r;
  end function PortExpect;

  function PullDrive(
    Dir, Ext : std_logic_vector(7 downto 0)
  ) return std_logic_vector is
    variable r : std_logic_vector(7 downto 0);
  begin
    for i in 0 to 7 loop
      if Dir(i) = '1' then
        r(i) := 'Z';
      else
        r(i) := Ext(i);
      end if;
    end loop;
    return r;
  end function PullDrive;

  procedure CheckPort(
    constant id      : in    AlertLogIDType;
    signal   CPURec  : inout AddressBusRecType;
    signal   PinsRec : inout StreamRecType;
    constant RsDir   : in    std_logic_vector(16 downto 0);
    constant RsLatch : in    std_logic_vector(16 downto 0);
    constant PinSel  : in    integer;
    constant PullSel : in    integer;
    constant Dir     : in    std_logic_vector(7 downto 0);
    constant Latch   : in    std_logic_vector(7 downto 0);
    constant Ext     : in    std_logic_vector(7 downto 0);
    constant msg     : in    string
  ) is
    variable Got : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RsDir, Dir);
    Write(CPURec, RsLatch, Latch);
    PinDrive(PinsRec, PullSel, PullDrive(Dir, Ext));
    WaitForClock(CPURec, 1);
    PinGet(PinsRec, PinSel, Got);
    AffirmIfEqual(id, Got, PortExpect(Dir, Latch, Ext), msg);
  end procedure CheckPort;

  function IntToSlv(v : integer; w : positive) return std_logic_vector is
    variable r : std_logic_vector(w - 1 downto 0);
    variable x : integer := v;
  begin
    for i in 0 to w - 1 loop
      if x mod 2 = 1 then
        r(i) := '1';
      else
        r(i) := '0';
      end if;
      x := x / 2;
    end loop;
    return r;
  end function IntToSlv;

  procedure PinGet(
    signal   PinsRec : inout StreamRecType;
    constant Pin     : in    integer;
    variable Value   : out   std_logic_vector(7 downto 0)
  ) is
    variable Raw : std_logic_vector(31 downto 0);
  begin
    PinsRec.ParamToModel <= SafeResize(IntToSlv(Pin, 4), 4);
    Get(PinsRec, Raw);
    Value := Raw(7 downto 0);
  end procedure PinGet;

  procedure PinCheck(
    constant id       : in AlertLogIDType;
    signal   PinsRec  : inout StreamRecType;
    constant Pin      : in integer;
    constant Expected : in std_logic_vector(7 downto 0);
    constant msg      : in string
  ) is
    variable Value : std_logic_vector(7 downto 0);
  begin
    PinGet(PinsRec, Pin, Value);
    AffirmIfEqual(id, to_x01(Value), Expected, msg);
  end procedure PinCheck;

  procedure QueryCount(
    signal   PinsRec : inout StreamRecType;
    constant Query   : in    integer;
    variable Value   : out   integer
  ) is
    variable Raw : std_logic_vector(31 downto 0);
  begin
    PinsRec.ParamToModel <= SafeResize(IntToSlv(Query, 4), 4);
    Get(PinsRec, Raw);
    Value := to_integer(unsigned(Raw));
  end procedure QueryCount;

  procedure PinDrive(
    signal   PinsRec : inout StreamRecType;
    constant Target  : in    integer;
    constant Value   : in    std_logic_vector(7 downto 0)
  ) is
  begin
    -- The selector goes in Send's Param argument: the two-argument Send
    -- overwrites ParamToModel with '-' (OSVVM LocalSend, see VC.md).
    Send(PinsRec, SafeResize(Value, 32), IntToSlv(Target, 4));
  end procedure PinDrive;

  procedure PinControl(
    signal   PinsRec : inout StreamRecType;
    constant Control : in    integer;
    constant Value   : in    integer
  ) is
  begin
    -- Selector in Param, as in PinDrive
    Send(PinsRec, IntToSlv(Value, 32), IntToSlv(Control, 4));
  end procedure PinControl;

end package body LH5810_TbPkg;
