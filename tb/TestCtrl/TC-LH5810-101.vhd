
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

  ---------------------------------------------------------------------------
  -- RS Address definitions
  --
  -- The AddressBusRecType interface uses these values to select the
  -- corresponding LH5810 register.
  ---------------------------------------------------------------------------
  constant RS_RESET_DIV : std_logic_vector(16 downto 0) :=
                          "00000000000000100";

  constant RS_U_READ    : std_logic_vector(16 downto 0) :=
                          "00000000000000101";

  constant RS_L_REG     : std_logic_vector(16 downto 0) :=
                          "00000000000000110";

  constant RS_F_REG     : std_logic_vector(16 downto 0) :=
                          "00000000000000111";

  constant RS_OPC_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001000";

  constant RS_G_REG     : std_logic_vector(16 downto 0) :=
                          "00000000000001001";

  constant RS_MSK_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001010";

  constant RS_IF_REG    : std_logic_vector(16 downto 0) :=
                          "00000000000001011";

  constant RS_DDA_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001100";

  constant RS_DDB_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001101";

  constant RS_OPA_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001110";

  constant RS_OPB_REG   : std_logic_vector(16 downto 0) :=
                          "00000000000001111";


  ---------------------------------------------------------------------------
  -- Extended RS definition
  --
  -- RS_D is used by the VC to represent the direct D-bus access.
  ---------------------------------------------------------------------------
  constant RS_D : std_logic_vector(16 downto 0) :=
                  "00000000000000000";


  ---------------------------------------------------------------------------
  -- Test values
  ---------------------------------------------------------------------------
  constant VAL_A : std_logic_vector(7 downto 0) := x"A5";
  constant VAL_B : std_logic_vector(7 downto 0) := x"3C";
  constant VAL_C : std_logic_vector(7 downto 0) := x"F0";

  constant VAL_00 : std_logic_vector(7 downto 0) := x"00";
  constant VAL_FF : std_logic_vector(7 downto 0) := x"FF";


  ---------------------------------------------------------------------------
  -- OSVVM synchronization / randomization
  ---------------------------------------------------------------------------
  signal TestDone : BarrierType;

  signal UART_SB : ScoreboardIDType;

  shared variable RV : RandomPType;


begin

  ---------------------------------------------------------------------------
  -- ControlProc
  --
  -- Initializes the test and waits for completion.
  ---------------------------------------------------------------------------
  ControlProc : process
  begin

    SetTestName("TC-LH5810-101_CS0_RS3-RS0");

    UART_SB <= NewID("UART_SB");

    wait until nReset = '1';

    WaitForBarrier(TestDone, 100 ms);

    EndOfTestReports;

    std.env.stop;

    wait;

  end process ControlProc;


  ---------------------------------------------------------------------------
  -- LH5810Proc
  --
  -- TC-LH5810-101:
  --
  --   CS0 & RS3-RS0
  --
  -- Requirement intent:
  --
  --   Verify that the LH5810 CPU register interface correctly decodes
  --   RS3-RS0 when CS0 is selected.
  --
  -- The AddressBusRecType abstraction is used to generate the corresponding
  -- bus transactions. The actual CS/RS signal generation is performed by
  -- the CPU bus verification component connected to CPURec.
  ---------------------------------------------------------------------------
  LH5810Proc : process

    variable WriteData : std_logic_vector(7 downto 0);
    variable ReadData  : std_logic_vector(7 downto 0);


    -------------------------------------------------------------------------
    -- Check one CS0 / RS3-RS0 register selection
    -------------------------------------------------------------------------
    procedure CheckRS(
      constant RegName : in string;
      constant RSAddr  : in std_logic_vector(16 downto 0);
      constant TestVal : in std_logic_vector(7 downto 0)
    ) is
    begin

      Log(
        "TC-LH5810-101 : CS0 / " &
        RegName &
        " / RS=" &
        to_hstring(RSAddr) &
        " / DATA=" &
        to_hstring(TestVal),
        INFO
      );


      -----------------------------------------------------------------------
      -- WRITE cycle
      --
      -- The AddressBus VC converts this transaction into the corresponding
      -- LH5810 bus operation:
      --
      --   CS0       : selected
      --   RS3-RS0   : derived from RSAddr
      --   R/W       : WRITE
      --   D0-D7     : TestVal
      -----------------------------------------------------------------------
      Write(
        CPURec,
        RSAddr,
        TestVal
      );


      -----------------------------------------------------------------------
      -- READ cycle
      --
      -- The selected register must return its previously written value.
      -----------------------------------------------------------------------
      Read(
        CPURec,
        RSAddr,
        ReadData
      );


      -----------------------------------------------------------------------
      -- Verification
      -----------------------------------------------------------------------
      AffirmIfEqual(
        ReadData,
        TestVal,
        "TC-LH5810-101 : " &
        RegName &
        " RS selection/readback error: "
      );

    end procedure CheckRS;


  begin

    -------------------------------------------------------------------------
    -- Initialize random generator.
    -------------------------------------------------------------------------
    RV.InitSeed("TC-LH5810-101");


    -------------------------------------------------------------------------
    -- Wait for the CPU bus interface to become operational.
    -------------------------------------------------------------------------
    WaitForClock(CPURec, 2);

    wait until nReset = '1';

    WaitForClock(CPURec, 2);


    -------------------------------------------------------------------------
    -- TEST 1
    --
    -- Verify RS3-RS0 = 1100
    --
    -- DDA register
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : RS3-RS0 = 1100 -> DDA",
      INFO
    );

    CheckRS(
      "DDA",
      RS_DDA_REG,
      VAL_A
    );


    -------------------------------------------------------------------------
    -- TEST 2
    --
    -- Verify RS3-RS0 = 1101
    --
    -- DDB register
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : RS3-RS0 = 1101 -> DDB",
      INFO
    );

    CheckRS(
      "DDB",
      RS_DDB_REG,
      VAL_B
    );


    -------------------------------------------------------------------------
    -- TEST 3
    --
    -- Verify RS3-RS0 = 1110
    --
    -- OPA register
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : RS3-RS0 = 1110 -> OPA",
      INFO
    );

    CheckRS(
      "OPA",
      RS_OPA_REG,
      VAL_C
    );


    -------------------------------------------------------------------------
    -- TEST 4
    --
    -- Verify RS3-RS0 = 1111
    --
    -- OPB register
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : RS3-RS0 = 1111 -> OPB",
      INFO
    );

    CheckRS(
      "OPB",
      RS_OPB_REG,
      VAL_00
    );


    -------------------------------------------------------------------------
    -- TEST 5
    --
    -- Verify that the four adjacent RS values select four independent
    -- registers.
    --
    -- This is important because the objective of this test case is not
    -- merely register read/write functionality. It verifies the decoding
    -- of RS3-RS0.
    -------------------------------------------------------------------------

    Log(
      "TC-LH5810-101 : independent register selection",
      INFO
    );


    -------------------------------------------------------------------------
    -- RS = 1100 -> DDA
    -------------------------------------------------------------------------
    Write(
      CPURec,
      RS_DDA_REG,
      x"12"
    );


    -------------------------------------------------------------------------
    -- RS = 1101 -> DDB
    -------------------------------------------------------------------------
    Write(
      CPURec,
      RS_DDB_REG,
      x"34"
    );


    -------------------------------------------------------------------------
    -- RS = 1110 -> OPA
    -------------------------------------------------------------------------
    Write(
      CPURec,
      RS_OPA_REG,
      x"56"
    );


    -------------------------------------------------------------------------
    -- RS = 1111 -> OPB
    -------------------------------------------------------------------------
    Write(
      CPURec,
      RS_OPB_REG,
      x"78"
    );


    -------------------------------------------------------------------------
    -- Verify DDA
    -------------------------------------------------------------------------
    Read(
      CPURec,
      RS_DDA_REG,
      ReadData
    );

    AffirmIfEqual(
      ReadData,
      x"12",
      "TC-LH5810-101 : RS=1100 selected incorrect register: "
    );


    -------------------------------------------------------------------------
    -- Verify DDB
    -------------------------------------------------------------------------
    Read(
      CPURec,
      RS_DDB_REG,
      ReadData
    );

    AffirmIfEqual(
      ReadData,
      x"34",
      "TC-LH5810-101 : RS=1101 selected incorrect register: "
    );


    -------------------------------------------------------------------------
    -- Verify OPA
    -------------------------------------------------------------------------
    Read(
      CPURec,
      RS_OPA_REG,
      ReadData
    );

    AffirmIfEqual(
      ReadData,
      x"56",
      "TC-LH5810-101 : RS=1110 selected incorrect register: "
    );


    -------------------------------------------------------------------------
    -- Verify OPB
    -------------------------------------------------------------------------
    Read(
      CPURec,
      RS_OPB_REG,
      ReadData
    );

    AffirmIfEqual(
      ReadData,
      x"78",
      "TC-LH5810-101 : RS=1111 selected incorrect register: "
    );


    -------------------------------------------------------------------------
    -- TEST 6
    --
    -- Boundary data patterns for all four RS selections.
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : boundary data patterns",
      INFO
    );


    CheckRS(
      "DDA",
      RS_DDA_REG,
      x"00"
    );

    CheckRS(
      "DDB",
      RS_DDB_REG,
      x"FF"
    );

    CheckRS(
      "OPA",
      RS_OPA_REG,
      x"A5"
    );

    CheckRS(
      "OPB",
      RS_OPB_REG,
      x"5A"
    );


    -------------------------------------------------------------------------
    -- TEST 7
    --
    -- Randomized RS3-RS0 decoding.
    --
    -- Each iteration accesses all four registers using independent random
    -- values. This ensures that the RS decoder remains correct over many
    -- successive CS0 transactions.
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : randomized RS3-RS0 decoding",
      INFO
    );


    for i in 0 to 100 loop

      -----------------------------------------------------------------------
      -- RS = 1100 : DDA
      -----------------------------------------------------------------------
      WriteData := RV.RandSlv(0, 255, 8);

      Write(
        CPURec,
        RS_DDA_REG,
        WriteData
      );

      Read(
        CPURec,
        RS_DDA_REG,
        ReadData
      );

      AffirmIfEqual(
        ReadData,
        WriteData,
        "TC-LH5810-101 : iteration " &
        integer'image(i) &
        " : RS=1100 / DDA error: "
      );


      -----------------------------------------------------------------------
      -- RS = 1101 : DDB
      -----------------------------------------------------------------------
      WriteData := RV.RandSlv(0, 255, 8);

      Write(
        CPURec,
        RS_DDB_REG,
        WriteData
      );

      Read(
        CPURec,
        RS_DDB_REG,
        ReadData
      );

      AffirmIfEqual(
        ReadData,
        WriteData,
        "TC-LH5810-101 : iteration " &
        integer'image(i) &
        " : RS=1101 / DDB error: "
      );


      -----------------------------------------------------------------------
      -- RS = 1110 : OPA
      -----------------------------------------------------------------------
      WriteData := RV.RandSlv(0, 255, 8);

      Write(
        CPURec,
        RS_OPA_REG,
        WriteData
      );

      Read(
        CPURec,
        RS_OPA_REG,
        ReadData
      );

      AffirmIfEqual(
        ReadData,
        WriteData,
        "TC-LH5810-101 : iteration " &
        integer'image(i) &
        " : RS=1110 / OPA error: "
      );


      -----------------------------------------------------------------------
      -- RS = 1111 : OPB
      -----------------------------------------------------------------------
      WriteData := RV.RandSlv(0, 255, 8);

      Write(
        CPURec,
        RS_OPB_REG,
        WriteData
      );

      Read(
        CPURec,
        RS_OPB_REG,
        ReadData
      );

      AffirmIfEqual(
        ReadData,
        WriteData,
        "TC-LH5810-101 : iteration " &
        integer'image(i) &
        " : RS=1111 / OPB error: "
      );

    end loop;


    -------------------------------------------------------------------------
    -- TEST 8
    --
    -- Rapid consecutive RS changes.
    --
    -- The purpose is to verify that the RS decoder correctly follows
    -- successive CS0 transactions without requiring an idle transaction
    -- between different register selections.
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : consecutive RS changes",
      INFO
    );


    for i in 0 to 20 loop

      -----------------------------------------------------------------------
      -- DDA -> DDB -> OPA -> OPB
      -----------------------------------------------------------------------
      Write(CPURec, RS_DDA_REG, x"11");
      Write(CPURec, RS_DDB_REG, x"22");
      Write(CPURec, RS_OPA_REG, x"44");
      Write(CPURec, RS_OPB_REG, x"88");


      -----------------------------------------------------------------------
      -- Verify DDA
      -----------------------------------------------------------------------
      Read(CPURec, RS_DDA_REG, ReadData);

      AffirmIfEqual(
        ReadData,
        x"11",
        "TC-LH5810-101 : consecutive access DDA error: "
      );


      -----------------------------------------------------------------------
      -- Verify DDB
      -----------------------------------------------------------------------
      Read(CPURec, RS_DDB_REG, ReadData);

      AffirmIfEqual(
        ReadData,
        x"22",
        "TC-LH5810-101 : consecutive access DDB error: "
      );


      -----------------------------------------------------------------------
      -- Verify OPA
      -----------------------------------------------------------------------
      Read(CPURec, RS_OPA_REG, ReadData);

      AffirmIfEqual(
        ReadData,
        x"44",
        "TC-LH5810-101 : consecutive access OPA error: "
      );


      -----------------------------------------------------------------------
      -- Verify OPB
      -----------------------------------------------------------------------
      Read(CPURec, RS_OPB_REG, ReadData);

      AffirmIfEqual(
        ReadData,
        x"88",
        "TC-LH5810-101 : consecutive access OPB error: "
      );

    end loop;


    -------------------------------------------------------------------------
    -- Test complete.
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-101 : CS0 & RS3-RS0 test completed",
      INFO
    );


    -------------------------------------------------------------------------
    -- Synchronize with ControlProc.
    -------------------------------------------------------------------------
    WaitForBarrier(TestDone);

    wait;

  end process LH5810Proc;


end architecture TC_001;
