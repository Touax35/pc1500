-- SPDX-License-Identifier: GPL-3.0-or-later

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library osvvm;
context osvvm.OsvvmContext;
use osvvm.ScoreboardPkg_slv.all;
use osvvm.RandomPkg.all;
library osvvm_common;
context osvvm_common.OsvvmCommonContext;


architecture TC_002 of TestCtrl_LH5810 is

  -- RS Address definitions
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

  -- Extended RS definitions (for VC control only)
  -- when RS_D is sent to VC, only D bus is set, all others remain inactive
  constant RS_D         : std_logic_vector(16 downto 0) := "00000000000000000";

  constant VAL_A        : std_logic_vector(7 downto 0) := x"A5";  -- 1010_0101
  constant VAL_B        : std_logic_vector(7 downto 0) := x"3C";  -- 0011_1100
  constant VAL_C        : std_logic_vector(7 downto 0) := x"F0";  -- 1111_0000
  constant VAL_HALF     : std_logic_vector(7 downto 0) := x"0F";  -- half byte mask


  signal TestDone : BarrierType;
  signal UART_SB : ScoreboardIDType;
  shared variable RV : RandomPType;

begin

  ------------------------------------------------------------
  -- ControlProc : Initialisation et Rapport final
  ------------------------------------------------------------
  ControlProc : process
  begin

    SetTestName("TC_002_Register_Select_Decode");
    UART_SB <= NewID("UART_SB");
    --SetLogEnable(INFO, TRUE);

    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);

    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  -- LH5810Proc
  LH5810Proc : process

    constant MSG : string :=
      "The selected register exactly matches the RS3:RS0 decode table of the specification: ";

    variable WData : std_logic_vector(7 downto 0);
    variable RData : std_logic_vector(7 downto 0);
    variable DirA  : std_logic_vector(7 downto 0);
    variable DirB  : std_logic_vector(7 downto 0);

    -- Write a random value, read it back, and compare the bits selected by Mask.
    -- Used for the registers that the operation table (3-4-1) lists with both
    -- a "stored in" row and a "sent on the data bus" row.
    procedure CheckReadWrite(
      constant RegName : in string;
      constant RSAddr  : in std_logic_vector(16 downto 0);
      constant Mask    : in std_logic_vector(7 downto 0)
    ) is
    begin
      WData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RSAddr, WData);
      Read(CPURec,  RSAddr, RData);
      AffirmIfEqual(RData and Mask, WData and Mask, MSG & RegName & " ");
    end procedure CheckReadWrite;

    -- Write a random value to OPA / OPB and read the port back.
    -- The read returns the port pins, not the latch (3-4-1): an output bit
    -- (DDx=1) carries the latch value, an input bit (DDx=0) carries the
    -- testbench pull-up, which reads as '1'.
    procedure CheckPort(
      constant RegName : in string;
      constant RSAddr  : in std_logic_vector(16 downto 0);
      constant Dir     : in std_logic_vector(7 downto 0)
    ) is
    begin
      WData := RV.RandSlv(0, 255, 8);
      Write(CPURec, RSAddr, WData);
      Read(CPURec,  RSAddr, RData);
      AffirmIfEqual(RData, (WData and Dir) or (not Dir), MSG & RegName & " ");
    end procedure CheckPort;

  begin
    RV.InitSeed("tb_seed");

    Log("TC-002 Register-select decode (CS2=0, CS1=1, CS0=1)");
--Requirements covered	REQ-LH5810-0002 
--REQ-LH5810-1301
--Preconditions	Controller out of reset.
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

--Procedure	    1. Set CS2=0, CS1=1, CS0=1.
--    2. Sweep RS3:RS0 through all combinations of the operation table (§3-4-1).
--    3. For each combination, verify which register is actually addressed (read/write).
--Expected result	The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.

    for i in 0 to 100 loop

      -- RS=0100 write: resets the divider. The table has no read row.
      Write(CPURec, RS_RESET_DIV, RV.RandSlv(0, 255, 8));

      -- RS=0101 read: U register. The table has no write row, and no byte
      -- is received in this test, so the value is not checked here.
      Read(CPURec, RS_U_READ, RData);

      -- RS=0110 write: L register, starts a transmission. No read row.
      Write(CPURec, RS_L_REG, RV.RandSlv(0, 255, 8));

      -- RS=0111 write: F register. No read row.
      Write(CPURec, RS_F_REG, RV.RandSlv(0, 255, 8));

      -- RS=1000 / 1001: OPC and G, read/write on all 8 bits.
      CheckReadWrite("OPC", RS_OPC_REG, x"FF");
      CheckReadWrite("G",   RS_G_REG,   x"FF");

      -- RS=1010: MSK. Bits 3:0 are read/write. On a read, bits 7:4 carry
      -- CL1, SD1, PB7 and IRQ (3-3-2 item 2).
      CheckReadWrite("MSK", RS_MSK_REG, x"0F");

      -- RS=1011: IF. IF0 and IF1 are read/write. RD and TD are read only
      -- (3-3-2 item 3).
      CheckReadWrite("IF",  RS_IF_REG,  x"03");

      -- RS=1100 / 1101: DDA and DDB, read/write on all 8 bits.
      CheckReadWrite("DDA", RS_DDA_REG, x"FF");
      DirA := WData;
      CheckReadWrite("DDB", RS_DDB_REG, x"FF");
      DirB := WData;

      -- RS=1110 / 1111: OPA and OPB writes, PA and PB pin reads.
      CheckPort("OPA", RS_OPA_REG, DirA);
      CheckPort("OPB", RS_OPB_REG, DirB);

      wait for 100 us;
    end loop;

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_002;
