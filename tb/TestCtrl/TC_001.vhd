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


architecture TC_001 of TestCtrl_LH5810 is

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

    SetTestName("TC_001_Register_Access_Data_Bus");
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
    variable Data1 : std_logic_vector(7 downto 0);
    variable Data2 : std_logic_vector(7 downto 0);
  begin
    RV.InitSeed("tb_seed");

--    Log("TC-001	Register access via data bus D0-D7 and CS/RS signals");
-- Requirements covered	REQ-LH5810-0001
-- Preconditions	Controller powered and out of reset.
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

-- Procedure	    1. Set CS2:CS0 and RS3:RS0 to a valid register-select combination.
--     2. Perform a write cycle (R/W=0) with a test value on D0-D7.
--     3. Perform a read cycle (R/W=1) on the same register.
-- Expected result	The write is accepted and the read returns the value that was written on D0-D7 (for registers accessible in both read and write).


    -- A read at RS=1110 returns the PA pins, not the OPA latch (spec 3-4-1).
    -- Put PA in output mode so that the pins carry the value written to OPA.
    Write(CPURec, RS_DDA_REG, x"FF");

    for i in 0 to 100 loop
      Data1 := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPA_REG, Data1);
      Read(CPURec, RS_OPA_REG, Data2);
      AffirmIfEqual(Data1, Data2, "The write is accepted and the read returns the value that was written on D0-D7 (for registers accessible in both read and write).");

      wait for 100 us;
    end loop;

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_001;
