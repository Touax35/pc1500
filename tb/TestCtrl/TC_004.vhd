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


architecture TC_004 of TestCtrl_LH5810 is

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

    SetTestName("TC_004_Read_U_Clears_RD");
    UART_SB <= NewID("UART_SB");
    --SetLogEnable(INFO, TRUE);

    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);

    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  TransmitterProc : process
    variable Rv : RandomPType;
    variable TxData : std_logic_vector(7 downto 0);
    variable Data_w_RS_U_READ : std_logic_vector(7 downto 0);                  
    variable Data_r_RS_U_READ : std_logic_vector(7 downto 0);                  
    variable Data_r_RS_IF_REG : std_logic_vector(7 downto 0);                  
    constant RS_IF_RD_MASK    : std_logic_vector(7 downto 0) := x"04";  -- IF bit 2 = RD
    variable PollCount        : integer;

  begin
    Rv.InitSeed(Rv'instance_name);

    Log("TC-003 Read of register U and clearing of the RD flag", INFO);
--Requirements covered	REQ-LH5810-0003 
--REQ-LH5810-0004 
--REQ-LH5810-0006 
--REQ-LH5810-1302
--Preconditions	A byte has been received serially and stored in U (RD=1).
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    WaitForClock(StreamTxRec, 500);

    -- Preconditions: receive one byte, then wait until RD is set.
    Data_w_RS_U_READ    := RV.RandSlv(0, 255, 8);
    Send(StreamTxRec, Data_w_RS_U_READ);

    PollCount := 0;
    loop
      Read(CPURec,  RS_IF_REG    , Data_r_RS_IF_REG   );
      exit when (Data_r_RS_IF_REG and RS_IF_RD_MASK) = RS_IF_RD_MASK;
      PollCount := PollCount + 1;
      exit when PollCount = 1000;
    end loop;
    AffirmIfEqual(Data_r_RS_IF_REG and RS_IF_RD_MASK, RS_IF_RD_MASK, "RD is set once a byte has been received and stored in U.");

    -- Procedure: read U, then read IF again to observe RD.
    Read(CPURec,  RS_U_READ    , Data_r_RS_U_READ   );
    Read(CPURec,  RS_IF_REG    , Data_r_RS_IF_REG   );
    AffirmIfEqual(Data_r_RS_U_READ, Data_w_RS_U_READ, "D0-D7 contain exactly the content of U.");
    AffirmIfEqual(Data_r_RS_IF_REG and RS_IF_RD_MASK, x"00", "RD is cleared to 0 as a result of the read of U.");

    WaitForBarrier(TestDone);
    wait;
  end process TransmitterProc;

end architecture TC_004;
