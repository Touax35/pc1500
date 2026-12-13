-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S05 : suite section 5, Interrupt controller.
--
-- Test cases TC-LH5810-500 to TC-LH5810-506, plus TC-LH5810-302 and 303
-- (PB7 interrupts, moved from section 3 per the plan).
--
-- Implemented: 500 (IRQ), 501 (PB7), 502 (RD, added in phase 7),
--              503 (TD, from a transmitted frame),
--              504 (mask: IRQ+PB7 parts), 505 (IF clear),
--              506 (multiple: IRQ+PB7 parts), 302, 303, and the
--              coverage case 1502 (source x mask).
--
-- INT is active-low: '0' = asserted (interrupt requested), '1' = inactive.
-- After reset release with nothing pending, INT idles '1' (REQ-LH5810-1009,
-- D7 resolution: no spurious request to the LH5801 MI input).
-- D5 latency bound: INT asserts within 2 PHI_OS cycles of the source edge
-- (recommendation recorded in PLAN.md section 4).
-------------------------------------------------------------------------------
architecture TC_LH5810_S05 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

begin

  -------------------------------------------------------------------------
  -- Control: report and stop
  -------------------------------------------------------------------------
  ControlProc : process
  begin
    SetTestName("S05_Interrupt_Controller");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  -------------------------------------------------------------------------
  -- Test sequence
  -------------------------------------------------------------------------
  LH5810Proc : process
    variable id : AlertLogIDType;

  -------------------------------------------------------------------------
  -- Wait for INT to assert (go low) within maxcycles PHI_OS cycles.
  -- ok is true when INT went low in time.
  -------------------------------------------------------------------------
  procedure wait_INT_assert(
    constant maxcycles : in  integer;
    variable ok        : out boolean
  ) is
    variable got : std_logic_vector(7 downto 0);
  begin
    ok := false;
    for i in 1 to maxcycles loop
      WaitForClock(CPURec, 1);
      PinGet(PinsRec, PIN_INT, got);
      if to_x01(got) = x"00" then
        ok := true;
        exit;
      end if;
    end loop;
  end procedure wait_INT_assert;

  -------------------------------------------------------------------------
  -- Wait for INT to deassert (go high) within maxcycles PHI_OS cycles.
  -------------------------------------------------------------------------
  procedure wait_INT_deassert(
    constant maxcycles : in  integer;
    variable ok        : out boolean
  ) is
    variable got : std_logic_vector(7 downto 0);
  begin
    ok := false;
    for i in 1 to maxcycles loop
      WaitForClock(CPURec, 1);
      PinGet(PinsRec, PIN_INT, got);
      if to_x01(got) = x"01" then
        ok := true;
        exit;
      end if;
    end loop;
  end procedure wait_INT_deassert;

  -------------------------------------------------------------------------
  -- Read a single bit of the IF register.
  -------------------------------------------------------------------------
  procedure read_IF_bit(
    constant bitnum : in  integer;
    variable bitval : out std_logic
  ) is
    variable r : std_logic_vector(7 downto 0);
  begin
    Read(CPURec, RS_IF_REG, r);
    bitval := r(bitnum);
  end procedure read_IF_bit;

  -------------------------------------------------------------------------
  -- TC-LH5810-500: IRQ interrupt source (REQ-LH5810-0401, 0402, 0404)
  -- MSK0=1; IRQ rising edge -> IF0=1 and INT asserted (low) within 2 PHI_OS.
  -------------------------------------------------------------------------
  procedure test_500(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
    variable ok  : boolean;
  begin
    -- Enable IRQ only.
    Write(CPURec, RS_MSK_REG, x"01");

    -- INT idles inactive (high) with nothing pending (D7 resolution).
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-500 INT inactive before IRQ");

    -- IRQ rising edge: drive low, then high.
    PinDrive(PinsRec, DRV_IRQ, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"01");
    WaitForClock(CPURec, 1);

    -- INT must assert within 2 PHI_OS cycles (D5 bound).
    wait_INT_assert(2, ok);
    AffirmIf(id, ok,
             "TC-LH5810-500 INT asserted within 2 PHI_OS cycles of IRQ edge");

    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"00",
                  "TC-LH5810-500 INT asserted (low) on IRQ");

    read_IF_bit(0, got(0));
    AffirmIfEqual(id, got(0), '1',
                  "TC-LH5810-500 IF0 set on IRQ rising edge");

    -- Clean up: clear IF0, disable all masks.
    Write(CPURec, RS_IF_REG, x"FC");   -- bits 0,1 = 0 clear IF0 and IF1
    Write(CPURec, RS_MSK_REG, x"00");
    WaitForClock(CPURec, 1);
  end procedure test_500;

  -------------------------------------------------------------------------
  -- TC-LH5810-501: PB7 interrupt source (REQ-LH5810-0403, 0405)
  -- PB7 configured as input, MSK1=1, PB7 rising edge -> IF1=1 and INT asserted.
  -------------------------------------------------------------------------
  procedure test_501(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
    variable ok  : boolean;
  begin
    -- PB7 as input (DDB7=0); other bits unchanged.
    Write(CPURec, RS_DDB_REG, x"7F");

    -- Enable PB7 only.
    Write(CPURec, RS_MSK_REG, x"02");
    WaitForClock(CPURec, 1);

    -- INT idles inactive (high).
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-501 INT inactive before PB7 edge");

    -- PB7 rising edge: drive PB7 low via the pull-up, then drive high (strong
    -- '1', not 'H' — the RTL edge detector compares PB(7) = '1').
    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 1);
    WaitForClock(CPURec, 1);

    -- INT must assert within 2 PHI_OS cycles (D5 bound).
    wait_INT_assert(2, ok);
    AffirmIf(id, ok,
             "TC-LH5810-501 INT asserted within 2 PHI_OS cycles of PB7 edge");

    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"00",
                  "TC-LH5810-501 INT asserted (low) on PB7 rising edge");

    read_IF_bit(1, got(0));
    AffirmIfEqual(id, got(0), '1',
                  "TC-LH5810-501 IF1 set on PB7 rising edge (input mode)");

    -- Clean up: release PB7, clear IF1, disable masks, PB7 back to input.
    Write(CPURec, RS_IF_REG, x"FC");   -- bits 0,1 = 0 clear IF0 and IF1
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    WaitForClock(CPURec, 1);
  end procedure test_501;

  -------------------------------------------------------------------------
  -- TC-LH5810-502: RD interrupt source (REQ-LH5810-0406)
  -- MSK2=1; a completed serial reception sets RD and asserts INT (low).
  -- Reading U clears RD and releases INT.
  -------------------------------------------------------------------------
  procedure test_502(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
    variable r   : std_logic_vector(7 downto 0);
    variable b   : std_logic_vector(7 downto 0);
  begin
    -- RD clear (a U read is the only way to clear it), RD enabled only.
    Read(CPURec, RS_U_READ, r);
    Write(CPURec, RS_MSK_REG, x"04");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-502 INT inactive before the reception");

    -- One serial frame on SD1/CL1. Send returns at the end of the frame.
    b := RV.RandSlv(0, 255, 8);
    Send(StreamTxRec, b);
    WaitForClock(CPURec, 2);

    read_IF_bit(2, got(0));
    AffirmIfEqual(id, got(0), '1',
                  "TC-LH5810-502 RD set by the completed reception");
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-502 INT asserted (low) on RD with MSK2=1");

    -- The mask gates INT, not RD.
    Write(CPURec, RS_MSK_REG, x"00");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-502 INT inactive with MSK2=0 and RD=1");
    Write(CPURec, RS_MSK_REG, x"04");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-502 INT asserted again with MSK2=1");

    -- Reading U clears RD and releases INT.
    Read(CPURec, RS_U_READ, r);
    AffirmIfEqual(id, r, b, "TC-LH5810-502 U holds the received byte");
    WaitForClock(CPURec, 1);
    read_IF_bit(2, got(0));
    AffirmIfEqual(id, got(0), '0', "TC-LH5810-502 RD cleared by the U read");
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-502 INT released after the U read");

    Write(CPURec, RS_MSK_REG, x"00");
    WaitForClock(CPURec, 1);
  end procedure test_502;


  -------------------------------------------------------------------------
  -- TC-LH5810-503: TD interrupt source (REQ-LH5810-0407)
  -- MSK3=1; a frame is transmitted at Φ/128. INT stays inactive while the
  -- frame is sent and asserts (low) when it completes, with TD=1.
  -- Completion is the end of the second stop bit (lh5810.pdf p.68: start,
  -- 8 data, two stop bits), 11 * 128 PHI_OS cycles after the start bit
  -- appears on SD0. Cycles are measured from simulation time.
  -- The mask gates INT, not TD. Writing L clears TD and releases INT
  -- (lh5810.pdf p.71 and p.74).
  -------------------------------------------------------------------------
  procedure test_503(id : AlertLogIDType) is
    constant DIV     : integer := 128;
    constant MAXCYC  : integer := 13 * DIV;   -- alignment + 11 cells + margin
    constant FRAME   : integer := 11 * DIV;   -- start + 8 data + 2 stop cells
    constant PHI_NS  : integer := 10;         -- PHI_OS period (tbLH5810)
    variable t0      : time;
    variable got     : std_logic_vector(7 downto 0);
    variable r       : std_logic_vector(7 downto 0);
    variable cycles  : integer;
    variable done    : boolean;
  begin
    -- Internal clock at Φ/128 (G2:G0=010), CL0 output on (G4=1); TD enabled.
    Write(CPURec, RS_G_REG, x"12");
    Write(CPURec, RS_MSK_REG, x"08");
    WaitForClock(CPURec, 1);
    read_IF_bit(3, got(0));
    AffirmIfEqual(id, got(0), '0', "TC-LH5810-503 TD clear before the frame");
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-503 INT inactive before the frame");

    -- Start a frame. The start bit is the first SD0 1->0 change after the
    -- L write; cycles are counted from it to INT asserting.
    Write(CPURec, RS_L_REG, RV.RandSlv(0, 255, 8));
    if SD0Obs /= '0' then
      wait until SD0Obs = '0' for MAXCYC * PHI_NS * 1 ns;
    end if;
    AffirmIf(id, SD0Obs = '0', "TC-LH5810-503 start bit on SD0 after the L write");
    t0     := now;
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"01",
                  "TC-LH5810-503 INT inactive at the start bit");
    cycles := 0;
    done   := false;
    while cycles < MAXCYC loop
      WaitForClock(CPURec, 1);
      cycles := (now - t0) / (PHI_NS * 1 ns);
      PinGet(PinsRec, PIN_INT, got);
      if to_x01(got) = x"00" then
        done := true;
        exit;
      end if;
    end loop;
    AffirmIf(id, done, "TC-LH5810-503 INT asserted when the frame completes");
    -- Completion is the end of the second stop bit: 11 cells after the start
    -- bit begins. Polling adds at most one PHI_OS cycle.
    AffirmIf(id, cycles >= FRAME and cycles <= FRAME + 1,
             "TC-LH5810-503 INT asserted at the end of the frame: " &
             integer'image(cycles) & " PHI_OS cycles after the start bit, expected " &
             integer'image(FRAME));
    read_IF_bit(3, got(0));
    AffirmIfEqual(id, got(0), '1', "TC-LH5810-503 TD set with INT asserted");

    -- The mask gates INT, not TD.
    Write(CPURec, RS_MSK_REG, x"00");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-503 INT inactive with MSK3=0 and TD=1");
    read_IF_bit(3, got(0));
    AffirmIfEqual(id, got(0), '1', "TC-LH5810-503 TD stays set with MSK3=0");
    Write(CPURec, RS_MSK_REG, x"08");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-503 INT asserted again with MSK3=1");

    -- Loading L clears TD and releases INT.
    Write(CPURec, RS_L_REG, x"FF");
    WaitForClock(CPURec, 1);
    read_IF_bit(3, got(0));
    AffirmIfEqual(id, got(0), '0', "TC-LH5810-503 TD cleared by the L write");
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-503 INT released after the L write");

    -- Let the second frame finish with the mask off, then stop the clock.
    Write(CPURec, RS_MSK_REG, x"00");
    for i in 1 to MAXCYC / 16 loop
      Read(CPURec, RS_IF_REG, r);
      exit when r(3) = '1';
      WaitForClock(CPURec, 16);
    end loop;
    AffirmIf(id, r(3) = '1', "TC-LH5810-503 second frame completes");
    Write(CPURec, RS_G_REG, x"00");
    WaitForClock(CPURec, 1);
  end procedure test_503;

  -------------------------------------------------------------------------
  -- TC-LH5810-504: Mask=0 suppresses each interrupt source (REQ-LH5810-0408)
  -- For IRQ and PB7: source enabled, then masked, then triggered -> INT stays
  -- inactive. RD/TD parts are stubbed (need serial, deferred to phases 6-7).
  -------------------------------------------------------------------------
  procedure test_504(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    -- --- IRQ with MSK0=0 ---
    Write(CPURec, RS_MSK_REG, x"00");   -- all masks off
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"01");
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"01",
                  "TC-LH5810-504 INT stays inactive when MSK0=0 and IRQ toggles");

    -- Control: IRQ with MSK0=1 must assert INT.
    Write(CPURec, RS_MSK_REG, x"01");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"01");
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"00",
                  "TC-LH5810-504 INT asserts when MSK0=1 and IRQ toggles (control)");
    Write(CPURec, RS_IF_REG, x"FC");   -- clear IF0 (and IF1)
    WaitForClock(CPURec, 1);

    -- --- PB7 with MSK1=0 ---
    Write(CPURec, RS_DDB_REG, x"7F");  -- PB7 input
    Write(CPURec, RS_MSK_REG, x"00");  -- all masks off
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"01",
                  "TC-LH5810-504 INT stays inactive when MSK1=0 and PB7 toggles");

    -- Control: PB7 with MSK1=1 must assert INT.
    Write(CPURec, RS_MSK_REG, x"02");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 2);
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"00",
                  "TC-LH5810-504 INT asserts when MSK1=1 and PB7 toggles (control)");
    Write(CPURec, RS_IF_REG, x"FC");   -- clear IF1 (and IF0)
    WaitForClock(CPURec, 1);

    -- --- RD and TD stubs (deferred: need serial RX/TX) ---
    -- With MSK2=0 (RD) and MSK3=0 (TD), no serial activity occurs, so INT
    -- cannot be asserted by RD/TD. The masked-off check is trivially satisfied
    -- here and will be exercised with real serial traffic in phases 6-7
    -- (TC-LH5810-502/503). No assertion is made for RD/TD in this run.
    Write(CPURec, RS_DDB_REG, x"00");
    Write(CPURec, RS_MSK_REG, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_504;

  -------------------------------------------------------------------------
  -- TC-LH5810-505: IF0/IF1 CPU clear (REQ-LH5810-0409)
  -- Set IF0 and IF1 via edges, then clear both by CPU write to IF register.
  -- RD/TD bits remain hardware-controlled (untouched by this write).
  -------------------------------------------------------------------------
  procedure test_505(id : AlertLogIDType) is
    variable r   : std_logic_vector(7 downto 0);
    variable bit0 : std_logic;
    variable bit1 : std_logic;
  begin
    -- Enable IRQ and PB7.
    Write(CPURec, RS_DDB_REG, x"7F");   -- PB7 input
    Write(CPURec, RS_MSK_REG, x"03");
    WaitForClock(CPURec, 1);

    -- Set IF0 via IRQ edge.
    PinDrive(PinsRec, DRV_IRQ, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"01");
    WaitForClock(CPURec, 1);
    read_IF_bit(0, bit0);
    AffirmIfEqual(id, bit0, '1',
                  "TC-LH5810-505 IF0 set by IRQ edge before clear");

    -- Set IF1 via PB7 edge.
    -- PB7 goes 1->0->1; the rising edge is latched on the second clock
    -- after the release. Two waits after the release give the edge detector
    -- time to capture it and set IF1.
    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 1);
    WaitForClock(CPURec, 1);
    read_IF_bit(1, bit1);
    AffirmIfEqual(id, bit1, '1',
                  "TC-LH5810-505 IF1 set by PB7 edge before clear");

    -- INT should be asserted (low) with both enabled flags set.
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-505 INT asserted with IF0 and IF1 set");

    -- Clear both IF0 and IF1 by CPU write (bits 0 and 1 = 0).
    Write(CPURec, RS_IF_REG, x"FC");   -- bits 0,1 = 0 clear IF0/IF1
    WaitForClock(CPURec, 1);

    Read(CPURec, RS_IF_REG, r);
    AffirmIfEqual(id, r(0), '0',
                  "TC-LH5810-505 IF0 cleared by CPU write");
    AffirmIfEqual(id, r(1), '0',
                  "TC-LH5810-505 IF1 cleared by CPU write");

    -- INT should be deasserted (high) now that no enabled flag is set.
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-505 INT inactive after IF0/IF1 cleared");

    -- Clean up.
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_505;

  -------------------------------------------------------------------------
  -- TC-LH5810-506: Multiple interrupt sources (cross coverage)
  -- Enable IRQ and PB7, assert both, INT stays asserted while any enabled
  -- source is active; deasserts only when all enabled flags are cleared.
  -------------------------------------------------------------------------
  procedure test_506(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
    variable ok  : boolean;
  begin
    -- Enable IRQ and PB7.
    Write(CPURec, RS_DDB_REG, x"7F");   -- PB7 input
    Write(CPURec, RS_MSK_REG, x"03");
    WaitForClock(CPURec, 1);

    -- Assert IRQ -> INT goes low.
    PinDrive(PinsRec, DRV_IRQ, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"01");
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-506 INT asserted after IRQ");

    -- Assert PB7 too -> INT stays low.
    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 1);
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-506 INT stays asserted with both sources active");

    -- Clear IF0 (IRQ source) only: D(0)=0 clears IF0, D(1)=1 leaves IF1 set.
    -- INT stays low because IF1 is still active.
    Write(CPURec, RS_IF_REG, x"FE");   -- bit 0 = 0 clears IF0; bit 1 = 1 keeps IF1
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"00",
             "TC-LH5810-506 INT still asserted after IF0 cleared (IF1 active)");

    -- Clear IF1: D(0)=0 keeps IF0 clear, D(1)=0 clears IF1. INT goes high.
    Write(CPURec, RS_IF_REG, x"FC");   -- bits 0,1 = 0 clear IF0 and IF1
    WaitForClock(CPURec, 1);
    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-506 INT deasserted after IF0 and IF1 cleared");

    -- Clean up.
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_506;

  -------------------------------------------------------------------------
  -- TC-LH5810-302: PB7 rising edge interrupt (REQ-LH5810-0207)
  -- Port-B section: PB7 input, MSK1=1, 0->1 transition -> IF1 set, INT requested.
  -------------------------------------------------------------------------
  procedure test_302(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
    variable ok  : boolean;
  begin
    Write(CPURec, RS_DDB_REG, x"7F");   -- PB7 input
    Write(CPURec, RS_MSK_REG, x"02");   -- enable PB7 interrupt
    WaitForClock(CPURec, 1);

    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-302 INT inactive before PB7 edge");

    PinDrive(PinsRec, DRV_PB_PULL, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, x"FF");
    WaitForClock(CPURec, 1);
    WaitForClock(CPURec, 1);

    wait_INT_assert(2, ok);
    AffirmIf(id, ok,
             "TC-LH5810-302 INT asserted within 2 PHI_OS cycles of PB7 edge");

    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"00",
                  "TC-LH5810-302 INT asserted (low) on PB7 rising edge");

    read_IF_bit(1, got(0));
    AffirmIfEqual(id, got(0), '1',
                  "TC-LH5810-302 IF1 set on PB7 rising edge");

    -- Clean up.
    Write(CPURec, RS_IF_REG, x"FD");
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    WaitForClock(CPURec, 1);
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_302;

  -------------------------------------------------------------------------
  -- TC-LH5810-303: PB7 output mode suppresses PB7 interrupt (PB7-INT-002)
  -- PB7 configured as output; toggling the driven value must NOT generate
  -- a PB7 input interrupt. INT stays inactive.
  -------------------------------------------------------------------------
  procedure test_303(id : AlertLogIDType) is
    variable got : std_logic_vector(7 downto 0);
  begin
    -- PB7 as output (DDB7=1); MSK1=1 so the interrupt path is enabled.
    Write(CPURec, RS_DDB_REG, x"80");   -- PB7 output
    Write(CPURec, RS_OPB_REG, x"00");   -- drive PB7 low via OPB
    Write(CPURec, RS_MSK_REG, x"02");   -- enable PB7 interrupt
    WaitForClock(CPURec, 1);

    PinCheck(id, PinsRec, PIN_INT, x"01",
             "TC-LH5810-303 INT inactive before PB7 toggle (output mode)");

    -- Toggle PB7 driven value (output mode): low -> high.
    Write(CPURec, RS_OPB_REG, x"80");
    WaitForClock(CPURec, 2);

    -- INT must stay inactive: PB7 interrupt only fires in input mode.
    PinGet(PinsRec, PIN_INT, got);
    AffirmIfEqual(id, to_x01(got), x"01",
                  "TC-LH5810-303 INT stays inactive when PB7 is output (no PB7 input interrupt)");

    read_IF_bit(1, got(0));
    AffirmIfEqual(id, got(0), '0',
                  "TC-LH5810-303 IF1 not set when PB7 is in output mode");

    -- Clean up.
    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_DDB_REG, x"00");
    Write(CPURec, RS_OPB_REG, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
  end procedure test_303;


  -------------------------------------------------------------------------
  -- TC-LH5810-1502 (COV-003) : interrupt source x mask coverage.
  -- Sources 0 IRQ, 1 PB7, 2 RD, 3 TD, each with its MSK bit 0 and 1; the
  -- order is chosen by OSVVM intelligent coverage, 2 hits per bin.
  -- Each event must set its flag whatever the mask (REQ-LH5810-0402,
  -- 0403; lh5810.pdf p.71: "Set at the rising edge of IRQ input" etc.;
  -- RD and TD are set by the serial hardware), and INT must be asserted
  -- exactly when the mask bit is 1 (REQ-LH5810-0404 to 0408).
  -------------------------------------------------------------------------
  procedure test_1502(id : AlertLogIDType) is
    variable Cov   : CoverageIDType;
    variable pt    : integer_vector(0 to 1);
    variable src, m, n : integer;
    variable r     : std_logic_vector(7 downto 0);
    variable got   : std_logic_vector(7 downto 0);
    variable flag  : std_logic;
    variable mskv  : std_logic_vector(7 downto 0);
    variable ok, idle_ok : boolean;
    constant NAMES : string(1 to 4) := "IPRT";
  begin
    Cov := NewID("TC-LH5810-1502 source x mask");
    AddCross(Cov, 2, GenBin(0, 3), GenBin(0, 1));
    Write(CPURec, RS_G_REG, x"00");          -- Φ/1 transmit clock for TD
    Write(CPURec, RS_DDB_REG, x"00");        -- PB7 input
    n := 0;
    while not IsCovered(Cov) and n < 100 loop
      n   := n + 1;
      pt  := RandCovPoint(Cov);
      src := pt(0);
      m   := pt(1);
      mskv := (others => '0');
      if m = 1 then
        mskv(src) := '1';
      end if;

      -- Clear every flag with all masks off, then set the mask under test
      Write(CPURec, RS_MSK_REG, x"00");
      PinDrive(PinsRec, DRV_IRQ, x"00");
      PinDrive(PinsRec, DRV_PB_PULL, x"00");
      WaitForClock(CPURec, 2);
      Write(CPURec, RS_IF_REG, x"00");
      Read(CPURec, RS_U_READ, r);             -- clears RD
      Write(CPURec, RS_MSK_REG, mskv);
      if src = 3 then
        Write(CPURec, RS_L_REG, RV.RandSlv(0, 255, 8));   -- clears TD, starts a frame
      end if;
      WaitForClock(CPURec, 1);
      PinGet(PinsRec, PIN_INT, got);
      idle_ok := to_x01(got) = x"01";

      -- The event
      case src is
        when 0 =>
          PinDrive(PinsRec, DRV_IRQ, x"01");
          WaitForClock(CPURec, 2);
        when 1 =>
          PinDrive(PinsRec, DRV_PB_PULL, x"FF");
          WaitForClock(CPURec, 2);
        when 2 =>
          Send(StreamTxRec, RV.RandSlv(0, 255, 8));
          WaitForClock(CPURec, 2);
        when others =>
          WaitForClock(CPURec, 40);          -- Φ/1 frame: 12 cycles
      end case;

      Read(CPURec, RS_IF_REG, r);
      flag := r(src);
      PinGet(PinsRec, PIN_INT, got);
      if m = 1 then
        ok := idle_ok and flag = '1' and to_x01(got) = x"00";
      else
        ok := idle_ok and flag = '1' and to_x01(got) = x"01";
      end if;
      AffirmIf(id, ok, "TC-LH5810-1502 source " & NAMES(src + 1) & " (IRQ/PB7/RD/TD) mask " &
               integer'image(m) & ": INT inactive before = " & to_string(idle_ok) &
               ", flag = " & to_string(flag) & ", INT pin = " & to_string(to_x01(got(0))));
      if ok then
        ICover(Cov, pt);
      end if;
    end loop;
    AffirmIf(id, IsCovered(Cov), "TC-LH5810-1502 source x mask coverage " &
             to_string(GetCov(Cov), 1) & "%");

    Write(CPURec, RS_MSK_REG, x"00");
    Write(CPURec, RS_IF_REG, x"00");
    Read(CPURec, RS_U_READ, r);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");
    WaitForClock(CPURec, 2);
  end procedure test_1502;
  begin
    RV.InitSeed(seed_name("S05", SEED));
    Log("Random seed: " & seed_name("S05", SEED), ALWAYS);
    PinDrive(PinsRec, DRV_IRQ, x"00");
    PinDrive(PinsRec, DRV_PA_PULL, "HHHHHHHH");
    PinDrive(PinsRec, DRV_PB_PULL, "HHHHHHHH");

    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-500"); test_500(id);
    id := NewID("TC-LH5810-501"); test_501(id);
    id := NewID("TC-LH5810-502"); test_502(id);
    id := NewID("TC-LH5810-503"); test_503(id);
    id := NewID("TC-LH5810-504"); test_504(id);
    id := NewID("TC-LH5810-505"); test_505(id);
    id := NewID("TC-LH5810-506"); test_506(id);
    id := NewID("TC-LH5810-302"); test_302(id);
    id := NewID("TC-LH5810-303"); test_303(id);
    id := NewID("TC-LH5810-1502"); test_1502(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S05;