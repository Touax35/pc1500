-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- Test configurations for tbLH5810.
--
-- One configuration per test run. tools/run_tests.sh elaborates the
-- configuration named cfg_<run name with - replaced by _>. Section runs
-- (S01, S12, S13, S14) report one verdict per suite test case ID.
-------------------------------------------------------------------------------
library work;

configuration cfg_S01 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S01);
    end for;
  end for;
end configuration cfg_S01;

configuration cfg_S12 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S12);
    end for;
  end for;
end configuration cfg_S12;

configuration cfg_S13 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S13);
    end for;
  end for;
end configuration cfg_S13;

configuration cfg_S14 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S14);
    end for;
  end for;
end configuration cfg_S14;

configuration cfg_S02 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S02);
    end for;
  end for;
end configuration cfg_S02;

configuration cfg_S03 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S03);
    end for;
  end for;
end configuration cfg_S03;

configuration cfg_S04 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S04);
    end for;
  end for;
end configuration cfg_S04;

configuration cfg_S05 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S05);
    end for;
  end for;
end configuration cfg_S05;

configuration cfg_S06 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S06);
    end for;
  end for;
end configuration cfg_S06;

configuration cfg_S11 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S11);
    end for;
  end for;
end configuration cfg_S11;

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

configuration cfg_S09 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S09);
    end for;
  end for;
end configuration cfg_S09;

configuration cfg_S08 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S08);
    end for;
  end for;
end configuration cfg_S08;

configuration cfg_S10 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S10);
    end for;
  end for;
end configuration cfg_S10;

configuration cfg_S07 of tbLH5810 is
  for TestHarness
    for TestCtrl_1 : TestCtrl_LH5810
      use entity work.TestCtrl_LH5810(TC_LH5810_S07);
    end for;
  end for;
end configuration cfg_S07;
