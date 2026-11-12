architecture TC_001 of TestCtrl_LH5810 is

  ---------------------------------------------------------------------------
  -- RS Address definitions
  ---------------------------------------------------------------------------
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

  ---------------------------------------------------------------------------
  -- Extended RS definition
  ---------------------------------------------------------------------------
  constant RS_D : std_logic_vector(16 downto 0) :=
                  "00000000000000000";

  ---------------------------------------------------------------------------
  -- Test values
  ---------------------------------------------------------------------------
  constant VAL_A    : std_logic_vector(7 downto 0) := x"A5";
  constant VAL_B    : std_logic_vector(7 downto 0) := x"3C";
  constant VAL_C    : std_logic_vector(7 downto 0) := x"F0";
  constant VAL_HALF : std_logic_vector(7 downto 0) := x"0F";

  signal TestDone : BarrierType;
  signal UART_SB  : ScoreboardIDType;

  shared variable RV : RandomPType;


  ---------------------------------------------------------------------------
  -- TC-LH5810-100
  --
  -- Objective:
  --   Verify CPU register access through the 8-bit D0-D7 data bus using
  --   the register-select / chip-select mechanism represented by CPURec.
  --
  -- Procedure:
  --   1. Select a read/write register through its RS address.
  --   2. Write a known 8-bit value.
  --   3. Read the same register.
  --   4. Verify that D0-D7 contains the value previously written.
  --
  -- Verification mechanism:
  --   OSVVM Write()/Read() transactions on AddressBusRecType followed by
  --   AffirmIfEqual().
  ---------------------------------------------------------------------------
  procedure test_TC_LH5810_100(
    signal CPURec : inout AddressBusRecType) is

    variable WriteData : std_logic_vector(7 downto 0);
    variable ReadData  : std_logic_vector(7 downto 0);

    -------------------------------------------------------------------------
    -- Local helper for one register access
    -------------------------------------------------------------------------
    procedure check_register_access(
      constant RegName : in string;
      constant RSAddr  : in std_logic_vector(16 downto 0);
      constant TestVal : in std_logic_vector(7 downto 0)) is
    begin

      Log("TC-LH5810-100 : " &
          RegName &
          " write/read, value = " &
          to_hstring(TestVal), INFO);

      -----------------------------------------------------------------------
      -- Write cycle
      --
      -- CPURec generates the corresponding bus transaction:
      --   RS    = RSAddr
      --   D0-D7 = TestVal
      --   R/W   = write
      --   CS    = selected by AddressBusRecType
      -----------------------------------------------------------------------
      Write(CPURec, RSAddr, TestVal);

      -----------------------------------------------------------------------
      -- Read cycle
      --
      -- The returned register value is sampled on D0-D7.
      -----------------------------------------------------------------------
      Read(CPURec, RSAddr, ReadData);

      -----------------------------------------------------------------------
      -- Verify D0-D7
      -----------------------------------------------------------------------
      AffirmIfEqual(
        ReadData,
        TestVal,
        "TC-LH5810-100 " &
        RegName &
        " : D0-D7 readback mismatch: "
      );

    end procedure check_register_access;

  begin

    Log(
      "TC-LH5810-100 : CPU Register Bus Access via D0-D7/CS/RS",
      INFO
    );

    -------------------------------------------------------------------------
    -- Use deterministic values first.
    --
    -- A read at RS=1110 / RS=1111 returns the PA / PB pins, not the OPA /
    -- OPB latch (spec 3-4-1). Put both ports in output mode so that the
    -- pins carry the value written to the latch.
    -------------------------------------------------------------------------
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_DDB_REG, x"FF");

    check_register_access("OPA", RS_OPA_REG, x"A5");
    check_register_access("OPA", RS_OPA_REG, x"3C");
    check_register_access("OPA", RS_OPA_REG, x"F0");
    check_register_access("OPA", RS_OPA_REG, x"00");
    check_register_access("OPA", RS_OPA_REG, x"FF");

    -------------------------------------------------------------------------
    -- Verify another register selected by a different RS value.
    -------------------------------------------------------------------------
    check_register_access("OPB", RS_OPB_REG, x"A5");
    check_register_access("OPB", RS_OPB_REG, x"3C");
    check_register_access("OPB", RS_OPB_REG, x"F0");
    check_register_access("OPB", RS_OPB_REG, x"00");
    check_register_access("OPB", RS_OPB_REG, x"FF");

    -------------------------------------------------------------------------
    -- Direction registers are also read/write registers.
    -------------------------------------------------------------------------
    check_register_access("DDA", RS_DDA_REG, x"A5");
    check_register_access("DDA", RS_DDA_REG, x"5A");

    check_register_access("DDB", RS_DDB_REG, x"3C");
    check_register_access("DDB", RS_DDB_REG, x"C3");

    -------------------------------------------------------------------------
    -- Randomized D0-D7 data verification.
    --
    -- This specifically stresses the complete 8-bit data path rather than
    -- testing only a few fixed patterns.
    -------------------------------------------------------------------------
    Log(
      "TC-LH5810-100 : randomized D0-D7 register access",
      INFO
    );

    -- The DDA checks above left PA partly in input mode. Restore output mode.
    Write(CPURec, RS_DDA_REG, x"FF");

    for i in 0 to 100 loop

      WriteData := RV.RandSlv(0, 255, 8);

      Write(CPURec, RS_OPA_REG, WriteData);
      Read(CPURec, RS_OPA_REG, ReadData);

      AffirmIfEqual(
        ReadData,
        WriteData,
        "TC-LH5810-100 : OPA D0-D7 randomized readback mismatch: "
      );

    end loop;

  end procedure test_TC_LH5810_100;


begin

  ---------------------------------------------------------------------------
  -- Control process
  ---------------------------------------------------------------------------
  ControlProc : process
  begin

    SetTestName("TC-LH5810-100_CPU_Register_Bus_Access");

    UART_SB <= NewID("UART_SB");

    wait until nReset = '1';

    WaitForBarrier(TestDone, 100 ms);

    EndOfTestReports;

    std.env.stop;

    wait;

  end process ControlProc;


  ---------------------------------------------------------------------------
  -- TC-LH5810-100 execution process
  ---------------------------------------------------------------------------
  LH5810Proc : process

  begin

    RV.InitSeed("tb_seed");

    -------------------------------------------------------------------------
    -- Wait until the DUT is operational.
    -------------------------------------------------------------------------
    WaitForClock(CPURec, 2);

    wait until nReset = '1';

    WaitForClock(CPURec, 2);

    -------------------------------------------------------------------------
    -- Execute TC-LH5810-100
    -------------------------------------------------------------------------
    test_TC_LH5810_100(CPURec);

    -------------------------------------------------------------------------
    -- Synchronize with ControlProc.
    -------------------------------------------------------------------------
    WaitForBarrier(TestDone);

    wait;

  end process LH5810Proc;


end architecture TC_001;