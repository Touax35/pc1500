-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S14 : suite section 14, I/O controller operation decode.
--
-- Test cases TC-LH5810-1400 to TC-LH5810-1405, and the coverage case
-- TC-LH5810-1500 (operation table).
--
-- TC-LH5810-1404 is redefined. The requirement REQ-LH5810-1312 (latch only
-- when a latch operation is selected) has no operation in the table of spec
-- 3-4-1, so OPC is latched on every PΦ falling edge (owner decision D8). The
-- test checks that OPC does not change while PΦ is high.
-------------------------------------------------------------------------------
architecture TC_LH5810_S14 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  type snap_t is array (0 to 5) of std_logic_vector(7 downto 0);

begin
  -- PC-while-PΦ monitoring (TC-LH5810-1404) runs in vcLH5810Pins

  ControlProc : process
  begin
    SetTestName("S14_Operation_Decode");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- Poll the IF register until (IF and mask) = value.
  -------------------------------------------------------------------------
  procedure wait_IF(
    constant mask     : in  std_logic_vector(7 downto 0);
    constant value    : in  std_logic_vector(7 downto 0);
    constant maxreads : in  integer;
    variable ok       : out boolean
  ) is
    variable r : std_logic_vector(7 downto 0);
  begin
    ok := false;
    for i in 1 to maxreads loop
      Read(CPURec, RS_IF_REG, r);
      if (r and mask) = value then
        ok := true;
        exit;
      end if;
    end loop;
  end procedure wait_IF;

  procedure receive_byte(
    constant b  : in  std_logic_vector(7 downto 0);
    variable ok : out boolean
  ) is
  begin
    Send(StreamTxRec, b);
    wait_IF(x"04", x"04", 500, ok);
  end procedure receive_byte;

  -- Time from now to the next toggle of CL0
  procedure measure_next_toggle(
    variable dt : out time;
    variable ok : out boolean
  ) is
    variable n    : integer;
    variable last : integer;
    variable t0   : time;
  begin
    -- Count CL0 transitions from now on. dt is measured from the call to the
    -- transition time recorded by the pin VC, so it is exact to 1 ns.
    PinControl(PinsRec, CTRL_CLEAR, 0);
    t0 := now;
    ok := false;
    for i in 1 to 200 loop
      WaitForClock(CPURec, 1);
      QueryCount(PinsRec, Q_CL0_TOGGLES, n);
      if n > 0 then
        ok := true;
        exit;
      end if;
    end loop;
    QueryCount(PinsRec, Q_CL0_LAST_NS, last);
    dt := last * 1 ns - t0;
  end procedure measure_next_toggle;

  -- Read the registers that the write decode test checks.
  -- Index: 0 G, 1 DDA, 2 DDB, 3 OPC, 4 MSK (bits 3:0), 5 IF (bits 1:0).
  procedure take_snap(variable s : out snap_t) is
  begin
    Read(CPURec, RS_G_REG,   s(0));
    Read(CPURec, RS_DDA_REG, s(1));
    Read(CPURec, RS_DDB_REG, s(2));
    Read(CPURec, RS_OPC_REG, s(3));
    Read(CPURec, RS_MSK_REG, s(4));
    Read(CPURec, RS_IF_REG,  s(5));
  end procedure take_snap;

  -- Mask for the snapshot compare: only the bits the register holds
  function snap_mask(i : integer) return std_logic_vector is
  begin
    case i is
      when 4      => return x"0F";
      when 5      => return x"03";
      when others => return x"FF";
    end case;
  end function snap_mask;

  -------------------------------------------------------------------------
  -- TC-LH5810-1400 : every operation of the decode table is invoked and its
  -- defined result is seen. Write-only rows are invoked without a read
  -- check: RS=0100 (checked in S01 by TC-117), RS=0111 (F, see phase 8).
  -------------------------------------------------------------------------
  procedure test_1400(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable ok : boolean;
    variable v : std_logic_vector(7 downto 0);
  begin
    -- RS=0101 read: U, and RD is cleared by the same read
    v := RV.RandSlv(0, 255, 8);
    receive_byte(v, ok);
    AffirmIf(id, ok, "TC-LH5810-1400 RD set before the U read");
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1400 RS=0101 read returns U");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(2) = '0', "TC-LH5810-1400 RS=0101 read clears RD");

    -- RS=0110 write: L starts a transmission, which clears TD
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_L_REG, x"C3");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(3) = '0', "TC-LH5810-1400 RS=0110 write clears TD");
    wait_IF(x"08", x"08", 200, ok);
    AffirmIf(id, ok, "TC-LH5810-1400 RS=0110 write completes a transmission (TD set)");

    -- RS=0111 write: F is accepted (no read row in the table)
    Write(CPURec, RS_F_REG, x"2B");

    -- RS=0100 write: divider reset (checked by TC-LH5810-117)
    Write(CPURec, RS_RESET_DIV, x"00");

    -- Read/write rows
    v := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_OPC_REG, v);
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1400 RS=1000 write/read OPC");

    v := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_G_REG, v);
    Read(CPURec, RS_G_REG, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1400 RS=1001 write/read G");
    Write(CPURec, RS_G_REG, x"00");

    v := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_MSK_REG, v);
    Read(CPURec, RS_MSK_REG, r);
    AffirmIfEqual(id, r(3 downto 0), v(3 downto 0), "TC-LH5810-1400 RS=1010 write/read MSK");
    Write(CPURec, RS_MSK_REG, x"00");

    Write(CPURec, RS_IF_REG, x"03");
    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(1 downto 0), "11", "TC-LH5810-1400 RS=1011 write/read IF");
    Write(CPURec, RS_IF_REG, x"00");

    v := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_DDA_REG, v);
    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1400 RS=1100 write/read DDA");
    Write(CPURec, RS_DDA_REG, x"FF");
    Write(CPURec, RS_OPA_REG, x"5C");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PA, x"5C", "TC-LH5810-1400 RS=1110 write OPA drives PA");
    Write(CPURec, RS_DDA_REG, x"00");

    v := RV.RandSlv(0, 255, 8);
    Write(CPURec, RS_DDB_REG, v);
    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1400 RS=1101 write/read DDB");
    Write(CPURec, RS_DDB_REG, x"FF");
    Write(CPURec, RS_OPB_REG, x"A3");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_PB, x"A3", "TC-LH5810-1400 RS=1111 write OPB drives PB");
    Write(CPURec, RS_DDB_REG, x"00");
  end procedure test_1400;

  -------------------------------------------------------------------------
  -- TC-LH5810-1401 : the U read and the RD clear are one operation: RD is
  -- already 0 when the next access starts.
  -------------------------------------------------------------------------
  procedure test_1401(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable v : std_logic_vector(7 downto 0);
    variable ok : boolean;
  begin
    v := RV.RandSlv(0, 255, 8);
    receive_byte(v, ok);
    AffirmIf(id, ok, "TC-LH5810-1401 RD set before the U read");
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, v, "TC-LH5810-1401 U read returns the received byte");
    Read(CPURec, RS_IF_REG, r);
    AffirmIf(id, r(2) = '0', "TC-LH5810-1401 RD is 0 on the next access");
  end procedure test_1401;

  -------------------------------------------------------------------------
  -- TC-LH5810-1402 : each write routes D0-D7 to its own destination. After
  -- each write, the other registers still hold their values.
  -------------------------------------------------------------------------
  procedure test_1402(id : AlertLogIDType) is
    variable s0, s1, s2, sexp : snap_t;
    variable v : std_logic_vector(7 downto 0);
    variable target : integer;
  begin
    -- Known starting point
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_OPC_REG, x"00");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");

    for t in 0 to 7 loop
      take_snap(s0);
      v := RV.RandSlv(0, 255, 8);
      case t is
        when 0 => target := 0; Write(CPURec, RS_G_REG, v);
        when 1 => target := 1; Write(CPURec, RS_DDA_REG, v);
        when 2 => target := 2; Write(CPURec, RS_DDB_REG, v);
        when 3 => target := 3; Write(CPURec, RS_OPC_REG, v);
        when 4 => target := 4; Write(CPURec, RS_MSK_REG, v);
        when 5 => target := 5; Write(CPURec, RS_IF_REG, v);
        when 6 => target := -1; Write(CPURec, RS_OPA_REG, v);  -- DDA=00: PA not driven
        when others => target := -1; Write(CPURec, RS_OPB_REG, v); -- DDB=00: PB not driven
      end case;
      take_snap(s1);

      sexp := s0;
      if target >= 0 then
        sexp(target) := v;
      end if;
      for i in 0 to 5 loop
        AffirmIfEqual(id, s1(i) and snap_mask(i), sexp(i) and snap_mask(i),
                      "TC-LH5810-1402 write decode: only the addressed register changes");
      end loop;
      s2 := s1;
    end loop;

    Write(CPURec, RS_G_REG, x"00");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    Write(CPURec, RS_OPC_REG, x"00");
  end procedure test_1402;

  -------------------------------------------------------------------------
  -- TC-LH5810-1403 : each read returns its own source.
  -------------------------------------------------------------------------
  procedure test_1403(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_G_REG, x"5A");
    Write(CPURec, RS_OPC_REG, x"C3");
    Write(CPURec, RS_MSK_REG, x"0B");
    Write(CPURec, RS_IF_REG, x"01");
    Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, x"96");
    PinDrive(PinsRec, DRV_PB_PULL, x"69");
    WaitForClock(CPURec, 1);

    Read(CPURec, RS_G_REG, r);
    AffirmIfEqual(id, r, x"5A", "TC-LH5810-1403 RS=1001 read returns G");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"C3", "TC-LH5810-1403 RS=1000 read returns OPC");
    Read(CPURec, RS_MSK_REG, r);
    AffirmIfEqual(id, r(3 downto 0), x"B", "TC-LH5810-1403 RS=1010 read returns MSK");
    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(1 downto 0), "01", "TC-LH5810-1403 RS=1011 read returns IF");
    Read(CPURec, RS_DDA_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1403 RS=1100 read returns DDA");
    Read(CPURec, RS_DDB_REG, r);
    AffirmIfEqual(id, r, x"00", "TC-LH5810-1403 RS=1101 read returns DDB");
    Read(CPURec, RS_OPA_REG, r);
    AffirmIfEqual(id, to_x01(r), x"96", "TC-LH5810-1403 RS=1110 read returns the PA pins");
    Read(CPURec, RS_OPB_REG, r);
    AffirmIfEqual(id, to_x01(r), x"69", "TC-LH5810-1403 RS=1111 read returns the PB pins");

    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");
  end procedure test_1403;

  -------------------------------------------------------------------------
  -- TC-LH5810-1404 (redefined, see the header): OPC does not change while
  -- PΦ is high. The pin VC counts PC changes during PΦ high.
  -------------------------------------------------------------------------
  procedure test_1404(id : AlertLogIDType) is
    variable r : std_logic_vector(7 downto 0);
    variable viol : integer;
  begin
    Write(CPURec, RS_OPC_REG, x"A5");
    PinControl(PinsRec, CTRL_CLEAR, 0);
    PinControl(PinsRec, CTRL_MON_PHI, 1);
    WaitForClock(CPURec, 1);

    Write(CPURec, RS_D, x"3C");    -- PΦ pulse with 3C on D0-D7
    WaitForClock(CPURec, 2);
    PinControl(PinsRec, CTRL_MON_PHI, 0);

    QueryCount(PinsRec, Q_PHI_VIOL, viol);
    AffirmIf(id, viol = 0, "TC-LH5810-1404 PC does not change while PΦ is high");
    Read(CPURec, RS_OPC_REG, r);
    AffirmIfEqual(id, r, x"3C", "TC-LH5810-1404 OPC is latched from D0-D7 on the PΦ falling edge");
  end procedure test_1404;

  -------------------------------------------------------------------------
  -- TC-LH5810-1405 : only RS=0100 with R/W=0 resets the divider. Each
  -- neighbouring operation leaves the toggle phase unchanged: the next toggle
  -- comes exactly 640 ns (64 ΦOS cycles) after the previous one.
  -- G = 12: divide by 128, CL0 enabled.
  -------------------------------------------------------------------------
  procedure test_1405(id : AlertLogIDType) is
    variable dt : time;
    variable ok : boolean;
    variable t0, t1, t2 : time;
    variable v : std_logic_vector(7 downto 0);
    variable r : std_logic_vector(7 downto 0);
  begin
    Write(CPURec, RS_G_REG, x"12");

    for n in 0 to 3 loop
      -- Reset the divider and find a toggle
      Write(CPURec, RS_RESET_DIV, x"00");
      t0 := now;
      measure_next_toggle(dt, ok);
      t1 := t0 + dt;
      AffirmIf(id, ok, "TC-LH5810-1405 CL0 toggles after the reset");

      WaitForClock(CPURec, 5);

      -- Neighbouring operation
      v := RV.RandSlv(0, 255, 8);
      case n is
        when 0 => Read(CPURec, RS_U_READ, r);
        when 1 => Write(CPURec, RS_L_REG, v);
        when 2 => Write(CPURec, RS_F_REG, v);
        when others => Read(CPURec, RS_OPC_REG, r);
      end case;

      t0 := now;
      measure_next_toggle(dt, ok);
      t2 := t0 + dt;
      AffirmIf(id, ok, "TC-LH5810-1405 CL0 toggles after the neighbouring operation");
      AffirmIf(id, t2 - t1 = 640 ns,
               "TC-LH5810-1405 the neighbouring operation does not reset the divider");
    end loop;

    Write(CPURec, RS_G_REG, x"00");
  end procedure test_1405;

  -------------------------------------------------------------------------
  -- TC-LH5810-1500 (COV-001) : coverage of the 20 operation-table entries
  -- of lh5810.pdf p.74 (CS2:CS0 = 011; RS3:RS0 and R/W). OSVVM intelligent
  -- coverage picks the next operation; each bin needs 4 checked hits.
  -- A reference model of the registers checks every result. A bin is
  -- counted only when its check passed.
  --   bins: 0 0100W  1 0101R  2 0110W  3 0111W  4 1000W  5 1000R
  --         6 1001W  7 1001R  8 1010W  9 1010R 10 1011W 11 1011R
  --        12 1100W 13 1100R 14 1101W 15 1101R 16 1110W 17 1110R
  --        18 1111W 19 1111R
  -- PB7 stays an input (DDB7 = 0) and IRQ stays low, so IF0/IF1 change
  -- only by CPU writes. PA and PB are pulled up, so an input bit reads 1.
  -- A port read loads the input bits into OPA/OPB (lh5810.pdf p.72: "the
  -- contents of PAi are loaded into OPAi"; OPB "has the same function").
  -------------------------------------------------------------------------
  procedure test_1500(id : AlertLogIDType) is
    variable Cov : CoverageIDType;
    variable b, n : integer;
    variable ok   : boolean;
    variable v, r, x : std_logic_vector(7 downto 0);
    variable mG, mDDA, mDDB, mOPA, mOPB, mOPC, mU : std_logic_vector(7 downto 0);
    variable mF   : std_logic_vector(6 downto 0);
    variable mMSK : std_logic_vector(3 downto 0);
    variable mIF  : std_logic_vector(1 downto 0);
  begin
    Cov := NewID("TC-LH5810-1500 operation table");
    AddBins(Cov, 4, GenBin(0, 19));

    -- Known start: all registers written, a byte received into U
    mG := x"00"; mDDA := x"00"; mDDB := x"00"; mOPA := x"00"; mOPB := x"00";
    mOPC := x"00"; mF := (others => '0'); mMSK := "0000"; mIF := "00";
    Write(CPURec, RS_G_REG, mG);     Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00"); Write(CPURec, RS_DDA_REG, mDDA);
    Write(CPURec, RS_DDB_REG, mDDB); Write(CPURec, RS_OPA_REG, mOPA);
    Write(CPURec, RS_OPB_REG, mOPB); Write(CPURec, RS_OPC_REG, mOPC);
    Write(CPURec, RS_F_REG, x"00");
    mU := RV.RandSlv(0, 255, 8);
    receive_byte(mU, ok);
    AffirmIf(id, ok, "TC-LH5810-1500 setup: byte received into U");

    n := 0;
    while not IsCovered(Cov) and n < 1000 loop
      n := n + 1;
      b := RandCovPoint(Cov);
      v := RV.RandSlv(0, 255, 8);
      case b is
        when 0 =>                                   -- 0100W divider reset
          Write(CPURec, RS_RESET_DIV, v);
          Read(CPURec, RS_G_REG, r);
          ok := r = mG;
        when 1 =>                                   -- 0101R U, clears RD
          Read(CPURec, RS_U_READ, r);
          Read(CPURec, RS_IF_REG, x);
          ok := r = mU and x(2) = '0';
        when 2 =>                                   -- 0110W L, clears TD
          Write(CPURec, RS_L_REG, v);
          Read(CPURec, RS_IF_REG, x);
          ok := x(3) = '0';
        when 3 =>                                   -- 0111W F
          Write(CPURec, RS_F_REG, v);
          mF := v(6 downto 0);
          Read(CPURec, RS_F_REG, r);
          ok := r(6 downto 0) = mF;
        when 4 =>
          Write(CPURec, RS_OPC_REG, v); mOPC := v;
          WaitForClock(CPURec, 1);
          PinGet(PinsRec, PIN_PC, x);
          ok := x = mOPC;
        when 5 =>
          Read(CPURec, RS_OPC_REG, r); ok := r = mOPC;
        when 6 =>
          Write(CPURec, RS_G_REG, v); mG := v;
          Read(CPURec, RS_G_REG, r); ok := r = mG;
        when 7 =>
          Read(CPURec, RS_G_REG, r); ok := r = mG;
        when 8 =>
          Write(CPURec, RS_MSK_REG, v); mMSK := v(3 downto 0);
          Read(CPURec, RS_MSK_REG, r); ok := r(3 downto 0) = mMSK;
        when 9 =>
          Read(CPURec, RS_MSK_REG, r); ok := r(3 downto 0) = mMSK;
        when 10 =>
          Write(CPURec, RS_IF_REG, v); mIF := v(1 downto 0);
          Read(CPURec, RS_IF_REG, r); ok := r(1 downto 0) = mIF;
        when 11 =>
          Read(CPURec, RS_IF_REG, r); ok := r(1 downto 0) = mIF;
        when 12 =>
          Write(CPURec, RS_DDA_REG, v); mDDA := v;
          Read(CPURec, RS_DDA_REG, r); ok := r = mDDA;
        when 13 =>
          Read(CPURec, RS_DDA_REG, r); ok := r = mDDA;
        when 14 =>
          v(7) := '0';                              -- PB7 stays an input
          Write(CPURec, RS_DDB_REG, v); mDDB := v;
          Read(CPURec, RS_DDB_REG, r); ok := r = mDDB;
        when 15 =>
          Read(CPURec, RS_DDB_REG, r); ok := r = mDDB;
        when 16 =>
          Write(CPURec, RS_OPA_REG, v); mOPA := v;
          WaitForClock(CPURec, 1);
          PinGet(PinsRec, PIN_PA, x);
          ok := to_x01(x) = ((mOPA and mDDA) or not mDDA);
        when 17 =>
          Read(CPURec, RS_OPA_REG, r);
          x  := (mOPA and mDDA) or not mDDA;
          ok := to_x01(r) = x;
          mOPA := x;                                -- input bits loaded into OPA
        when 18 =>
          Write(CPURec, RS_OPB_REG, v); mOPB := v;
          WaitForClock(CPURec, 1);
          PinGet(PinsRec, PIN_PB, x);
          ok := to_x01(x) = ((mOPB and mDDB) or not mDDB);
        when others =>                              -- 19: 1111R
          Read(CPURec, RS_OPB_REG, r);
          x  := (mOPB and mDDB) or not mDDB;
          ok := to_x01(r) = x;
          mOPB := x;                                -- input bits loaded into OPB
      end case;
      AffirmIf(id, ok, "TC-LH5810-1500 operation bin " & integer'image(b) &
               ", data " & to_hxstring(v) & ", step " & integer'image(n));
      if ok then
        ICover(Cov, b);
      end if;
    end loop;
    AffirmIf(id, IsCovered(Cov),
             "TC-LH5810-1500 operation-table coverage " & to_string(GetCov(Cov), 1) &
             "% after " & integer'image(n) & " operations");

    Write(CPURec, RS_G_REG, x"00");   Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");  Write(CPURec, RS_DDA_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00"); Write(CPURec, RS_OPA_REG, x"00");
    Write(CPURec, RS_OPB_REG, x"00"); Write(CPURec, RS_OPC_REG, x"00");
    Write(CPURec, RS_F_REG, x"00");
    WaitForClock(CPURec, 2);
  end procedure test_1500;
  begin
    RV.InitSeed(seed_name("S14", SEED));
    Log("Random seed: " & seed_name("S14", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-1400"); test_1400(id);
    id := NewID("TC-LH5810-1401"); test_1401(id);
    id := NewID("TC-LH5810-1402"); test_1402(id);
    id := NewID("TC-LH5810-1403"); test_1403(id);
    id := NewID("TC-LH5810-1404"); test_1404(id);
    id := NewID("TC-LH5810-1405"); test_1405(id);
    id := NewID("TC-LH5810-1500"); test_1500(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S14;
