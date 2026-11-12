-------------------------------------------------------------------------------
-- Test case configurations for tbLH5810.
--
-- One configuration per test case. tools/run_tests.sh elaborates the
-- configuration named cfg_<test ID with - replaced by _>.
-------------------------------------------------------------------------------
library work;

configuration cfg_UartTest1 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(UartTest1);
    end for;
  end for;
end configuration cfg_UartTest1;

configuration cfg_TC_001 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_001);
    end for;
  end for;
end configuration cfg_TC_001;

configuration cfg_TC_002 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_002);
    end for;
  end for;
end configuration cfg_TC_002;

configuration cfg_TC_003 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_003);
    end for;
  end for;
end configuration cfg_TC_003;

configuration cfg_TC_004 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_004);
    end for;
  end for;
end configuration cfg_TC_004;

configuration cfg_TC_LH5810_100 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_100);
    end for;
  end for;
end configuration cfg_TC_LH5810_100;

configuration cfg_TC_LH5810_101 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_101);
    end for;
  end for;
end configuration cfg_TC_LH5810_101;
