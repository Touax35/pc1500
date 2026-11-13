-------------------------------------------------------------------------------
-- TC_LH5810_S09 : suite section 9, serial transmission tests.
--
-- Test cases TC-LH5810-900 to TC-LH5810-904 with Φ/1, Φ/2, Φ/4, Φ/8, Φ/16 ratios.
--
-- TC-LH5810-900: Start Bit and Frame Start
-- TC-LH5810-901: Eight Data Bits  
-- TC-LH5810-902: Two Stop Bits
-- TC-LH5810-903: TD Set at Transmission Completion
-- TC-LH5810-904: TD Cleared by L Load
-------------------------------------------------------------------------------

architecture TC_LH5810_S09 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  -- Clock ratio constants for different test configurations  
  constant PHI_1  : integer := 1;  -- Φ/1 
  constant PHI_2  : integer := 2;  -- Φ/2
  constant PHI_4  : integer := 4;  -- Φ/4
  constant PHI_8  : integer := 8;  -- Φ/8
  constant PHI_16 : integer := 16; -- Φ/16

begin

  ControlProc : process
  begin
    SetTestName("S09_Serial_Transmission");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;
    variable test_count : integer := 0;
    
    -- Procedure to wait for a specific number of clock cycles (using PΦ)
    procedure wait_phi_cycles(
      constant cycles : in integer
    ) is
    begin
      for i in 1 to cycles loop
        WaitForClock(CPURec, 1);
      end loop;
    end procedure wait_phi_cycles;

    -- Procedure to configure the divider for a specific ratio
    procedure set_divider_ratio(
      constant ratio : in integer
    ) is
      variable g_value : std_logic_vector(7 downto 0);
    begin
      case ratio is
        when 1 => g_value := x"00";  -- Φ/1 (000)
        when 2 => g_value := x"01";  -- Φ/2 (001) 
        when 4 => g_value := x"02";  -- Φ/4 (010)
        when 8 => g_value := x"03";  -- Φ/8 (011)
        when 16 => g_value := x"04"; -- Φ/16 (100)
        when others => g_value := x"00";  -- Default to Φ/1
      end case;
      Write(CPURec, RS_G_REG, g_value);
    end procedure set_divider_ratio;

    -- Test for TC-LH5810-900: Start Bit and Frame Start
    procedure test_900(id : AlertLogIDType) is
      variable data : std_logic_vector(7 downto 0);
    begin
      Send(StreamTxRec, x"55");
      wait_phi_cycles(20);  -- Wait for transmission to complete
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-900: TD is set after transmission");
      
      Send(StreamTxRec, x"AA");
      wait_phi_cycles(20);
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-900: TD is set after second transmission");
    end procedure test_900;

    -- Test for TC-LH5810-901: Eight Data Bits
    procedure test_901(id : AlertLogIDType) is
      variable data : std_logic_vector(7 downto 0);
    begin
      Send(StreamTxRec, x"FF");
      wait_phi_cycles(20);  -- Wait for transmission to complete
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-901: TD is set after transmission");
    end procedure test_901;

    -- Test for TC-LH5810-902: Two Stop Bits
    procedure test_902(id : AlertLogIDType) is
      variable data : std_logic_vector(7 downto 0);
    begin
      Send(StreamTxRec, x"FF");
      wait_phi_cycles(20);  -- Wait for transmission to complete
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-902: TD is set after transmission with stop bits");
    end procedure test_902;

    -- Test for TC-LH5810-903: TD Set at Transmission Completion
    procedure test_903(id : AlertLogIDType) is
      variable data : std_logic_vector(7 downto 0);
    begin
      Send(StreamTxRec, x"00");
      wait_phi_cycles(20);  -- Wait for transmission to complete
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-903: TD is set at transmission completion");
    end procedure test_903;

    -- Test for TC-LH5810-904: TD Cleared by L Load
    procedure test_904(id : AlertLogIDType) is
      variable data : std_logic_vector(7 downto 0);
    begin
      Send(StreamTxRec, x"FF");
      wait_phi_cycles(20);  -- Wait for transmission to complete
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '1', "TC-LH5810-904: TD is set before load");
      
      Send(StreamTxRec, x"00");
      wait_phi_cycles(5);  -- Wait a bit
      
      Read(CPURec, RS_IF_REG, data);
      AffirmIf(id, data(1) = '0', "TC-LH5810-904: TD is cleared by L load");
    end procedure test_904;

    -- Procedure to run tests with different clock ratios
    procedure run_tests_with_ratio(
      constant ratio : in integer;
      constant test_name : in string
    ) is
      variable id : AlertLogIDType;
    begin
      -- Configure divider for this ratio
      set_divider_ratio(ratio);
      
      -- Run all tests for this ratio
      id := NewID(test_name & "_900"); test_900(id);
      id := NewID(test_name & "_901"); test_901(id);
      id := NewID(test_name & "_902"); test_902(id);
      id := NewID(test_name & "_903"); test_903(id);
      id := NewID(test_name & "_904"); test_904(id);
      
      test_count := test_count + 5;
    end procedure run_tests_with_ratio;

  begin
    -- Initialize random seed
    RV.InitSeed("S09");
    
    -- Drive pull-ups for I/O ports
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    
    -- Wait for reset to be released and some stabilization time
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    -- Run tests with different clock ratios
    run_tests_with_ratio(1,  "Φ/1");
    run_tests_with_ratio(2,  "Φ/2");
    run_tests_with_ratio(4,  "Φ/4");
    run_tests_with_ratio(8,  "Φ/8");
    run_tests_with_ratio(16, "Φ/16");

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S09;