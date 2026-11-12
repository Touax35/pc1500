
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

    SetTestName("Uart_Transmitter_Test_1");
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


    variable Data_w_RS_RESET_DIV : std_logic_vector(7 downto 0);         
    variable Data_r_RS_RESET_DIV : std_logic_vector(7 downto 0);         
    variable Data_w_RS_U_READ    : std_logic_vector(7 downto 0);     
    variable Data_r_RS_U_READ    : std_logic_vector(7 downto 0);     
    variable Data_w_RS_L_REG     : std_logic_vector(7 downto 0);     
    variable Data_r_RS_L_REG     : std_logic_vector(7 downto 0);     
    variable Data_w_RS_F_REG     : std_logic_vector(7 downto 0);     
    variable Data_r_RS_F_REG     : std_logic_vector(7 downto 0);     
    variable Data_w_RS_OPC_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_OPC_REG   : std_logic_vector(7 downto 0);       
    variable Data_w_RS_G_REG     : std_logic_vector(7 downto 0);     
    variable Data_r_RS_G_REG     : std_logic_vector(7 downto 0);     
    variable Data_w_RS_MSK_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_MSK_REG   : std_logic_vector(7 downto 0);       
    variable Data_w_RS_IF_REG    : std_logic_vector(7 downto 0);       
    variable Data_r_RS_IF_REG    : std_logic_vector(7 downto 0);       
    variable Data_w_RS_DDA_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_DDA_REG   : std_logic_vector(7 downto 0);       
    variable Data_w_RS_DDB_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_DDB_REG   : std_logic_vector(7 downto 0);       
    variable Data_w_RS_OPA_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_OPA_REG   : std_logic_vector(7 downto 0);       
    variable Data_w_RS_OPB_REG   : std_logic_vector(7 downto 0);       
    variable Data_r_RS_OPB_REG   : std_logic_vector(7 downto 0);       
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
      Data_w_RS_RESET_DIV := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_RESET_DIV , Data_w_RS_RESET_DIV);
      Read(CPURec,  RS_RESET_DIV , Data_r_RS_RESET_DIV);

      Data_w_RS_U_READ    := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_U_READ    , Data_w_RS_U_READ   );
      Read(CPURec,  RS_U_READ    , Data_r_RS_U_READ   );

      Data_w_RS_L_REG     := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_L_REG     , Data_w_RS_L_REG    );
      Read(CPURec,  RS_L_REG     , Data_r_RS_L_REG    );

      Data_w_RS_F_REG     := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_F_REG     , Data_w_RS_F_REG    );
      Read(CPURec,  RS_F_REG     , Data_r_RS_F_REG    );

      Data_w_RS_OPC_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPC_REG   , Data_w_RS_OPC_REG  );
      Read(CPURec,  RS_OPC_REG   , Data_r_RS_OPC_REG  );

      Data_w_RS_G_REG     := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_G_REG     , Data_w_RS_G_REG    );
      Read(CPURec,  RS_G_REG     , Data_r_RS_G_REG    );

      Data_w_RS_MSK_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_MSK_REG   , Data_w_RS_MSK_REG  );
      Read(CPURec,  RS_MSK_REG   , Data_r_RS_MSK_REG  );

      Data_w_RS_IF_REG    := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_IF_REG    , Data_w_RS_IF_REG   );
      Read(CPURec,  RS_IF_REG    , Data_r_RS_IF_REG   );

      Data_w_RS_DDA_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_DDA_REG   , Data_w_RS_DDA_REG  );
      Read(CPURec,  RS_DDA_REG   , Data_r_RS_DDA_REG  );

      Data_w_RS_DDB_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_DDB_REG   , Data_w_RS_DDB_REG  );
      Read(CPURec,  RS_DDB_REG   , Data_r_RS_DDB_REG  );

      Data_w_RS_OPA_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPA_REG   , Data_w_RS_OPA_REG  );
      Read(CPURec,  RS_OPA_REG   , Data_r_RS_OPA_REG  );

      Data_w_RS_OPB_REG   := RV.RandSlv(0, 255, 8);
      Write(CPURec, RS_OPB_REG   , Data_w_RS_OPB_REG  );
      Read(CPURec,  RS_OPB_REG   , Data_r_RS_OPB_REG  );

      AffirmIfEqual(Data_w_RS_RESET_DIV, Data_r_RS_RESET_DIV, "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_U_READ   , Data_r_RS_U_READ   , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_L_REG    , Data_r_RS_L_REG    , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_F_REG    , Data_r_RS_F_REG    , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_OPC_REG  , Data_r_RS_OPC_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_G_REG    , Data_r_RS_G_REG    , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_MSK_REG  , Data_r_RS_MSK_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_IF_REG   , Data_r_RS_IF_REG   , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_DDA_REG  , Data_r_RS_DDA_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_DDB_REG  , Data_r_RS_DDB_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_OPA_REG  , Data_r_RS_OPA_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");
      AffirmIfEqual(Data_w_RS_OPB_REG  , Data_r_RS_OPB_REG  , "The selected register exactly matches the RS3:RS0 decode table of the specification for every combination tested.");

      wait for 100 us;
    end loop;

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_002;
