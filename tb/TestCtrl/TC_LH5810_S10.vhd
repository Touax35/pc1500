-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S10 : suite section 10, serial modulation / cassette interface
-- (phase 8).
--
-- Test cases TC-LH5810-1000 to TC-LH5810-1005, and the coverage case
-- TC-LH5810-1507 (FX x FY).
--
-- Source: lh5810.pdf p.69 (item 5D) and p.72 (F register).
--   SD0 = SX0 · FX + /SX0 · FY   when F6 = 1 (modulated)
--   SD0 = SX0                    when F6 = 0 (normal)
--   F2:F0 select FX and F5:F3 select FY: 000 = Φ/64, 001 = Φ/128,
--   010 = Φ/256, 011 = Φ/512, 100 = Φ/1024. Codes 101 to 111 are not
--   defined by the PDF and are not used here.
--
-- Observation: SD0 and CL0 come in on the SD0Obs and CL0Obs ports.
-- The transmit clock is Φ/4096 (G = 0x17: G4 = 1 CL0 output, G3 = 0
-- internal, G2:G0 = 111), so one bit cell is 4096 PHI_OS cycles and holds
-- at least three periods of the slowest carrier (Φ/1024).
--
-- Cell monitor (capture_cells): a cell starts at each CL0 rising edge and
-- lasts d PHI_OS cycles. SD0 edges closer than GUARD to either end of the
-- cell are ignored, so the switch between FX and FY at a cell boundary is
-- not measured. Inside the window the monitor counts SD0 transitions and
-- measures the interval between consecutive SD0 rising edges. A cell is
-- "1" when that interval equals the FX period, "0" when it equals the FY
-- period, in every interval of the cell. The frame is the first "0" cell
-- (start bit) and the ten cells after it: 8 data bits LSB first, 2 stop bits.
--
-- Only the frame cells are checked. The PDF equation also defines SD0 while
-- idle (SX0 = 1, so SD0 = FX), but the tests do not rely on it beyond
-- finding the start bit.
--
-- The duty cycle of FX and FY is not given by the PDF and is not checked:
-- only rising-edge to rising-edge periods are measured.
-------------------------------------------------------------------------------
architecture TC_LH5810_S10 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  constant PHI_NS : integer := 10;                 -- PHI_OS period (tbLH5810)
  constant PHI    : time    := PHI_NS * 1 ns;
  constant D_TX   : integer := 4096;               -- transmit divisor
  constant G_TX   : std_logic_vector(7 downto 0) := x"17";
  constant GUARD  : time    := 4 * PHI;            -- ignored at each cell end
  constant NCELL  : integer := 13;                 -- cells captured per frame

  type cell_t is record
    n_trans : integer;     -- SD0 transitions inside the window
    n_rise  : integer;     -- SD0 rising edges inside the window
    period  : time;        -- first rising-to-rising interval
    uniform : boolean;     -- every interval equals period
    level   : std_logic;   -- SD0 at the CL0 falling edge (mid cell)
  end record;
  type cells_t is array (0 to NCELL - 1) of cell_t;

  -- Carrier period for an FX/FY code 0..4
  function carrier(code : integer) return time is
  begin
    return 64 * (2 ** code) * PHI;
  end function carrier;

  -- Expected frame: cell 0 start, cells 1-8 data LSB first, cells 9-10 stop
  function frame_bits(b : std_logic_vector(7 downto 0)) return std_logic_vector is
    variable f : std_logic_vector(0 to 10);
  begin
    f(0) := '0';
    for i in 0 to 7 loop
      f(i + 1) := b(i);
    end loop;
    f(9)  := '1';
    f(10) := '1';
    return f;
  end function frame_bits;

  function f_value(f6 : std_logic; fy, fx : integer) return std_logic_vector is
  begin
    return '0' & f6 & std_logic_vector(to_unsigned(fy, 3)) & std_logic_vector(to_unsigned(fx, 3));
  end function f_value;

begin

  ControlProc : process
  begin
    SetTestName("S10_Serial_Modulation");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 200 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  LH5810Proc : process
    variable id  : AlertLogIDType;
    variable Cov : CoverageIDType;

    -- Wait for a CL0 rising edge, so that the L write that follows lands
    -- early in a cell and the start bit begins at the next CL0 rising edge.
    procedure sync_cl0 is
    begin
      if CL0Obs = '1' then
        wait until CL0Obs = '0';
      end if;
      wait until CL0Obs = '1';
    end procedure sync_cl0;

    -- Record NCELL cells, each starting at a CL0 rising edge
    procedure capture_cells(variable cells : out cells_t) is
      variable sd_p, cl_p : std_logic;
      variable k          : integer := -1;
      variable t_start    : time    := 0 ns;
      variable t_rise     : time    := 0 ns;
      variable c          : cell_t;
    begin
      sd_p := SD0Obs;
      cl_p := CL0Obs;
      loop
        wait on SD0Obs, CL0Obs;
        if CL0Obs /= cl_p then
          if CL0Obs = '1' and cl_p = '0' then
            if k >= 0 then
              cells(k) := c;
            end if;
            k := k + 1;
            exit when k = NCELL;
            c       := (n_trans => 0, n_rise => 0, period => 0 ns, uniform => true, level => 'X');
            t_start := now;
          elsif CL0Obs = '0' and k >= 0 then
            c.level := SD0Obs;
          end if;
          cl_p := CL0Obs;
        end if;
        if SD0Obs /= sd_p then
          if k >= 0 and now > t_start + GUARD and now < t_start + D_TX * PHI - GUARD then
            c.n_trans := c.n_trans + 1;
            if SD0Obs = '1' then
              if c.n_rise = 1 then
                c.period := now - t_rise;
              elsif c.n_rise > 1 and now - t_rise /= c.period then
                c.uniform := false;
              end if;
              c.n_rise := c.n_rise + 1;
              t_rise   := now;
            end if;
          end if;
          sd_p := SD0Obs;
        end if;
      end loop;
    end procedure capture_cells;

    -- Start the transmission of b and capture its cells
    procedure send_and_capture(
      constant b     : in  std_logic_vector(7 downto 0);
      variable cells : out cells_t
    ) is
    begin
      sync_cl0;
      Write(CPURec, RS_L_REG, b);
      capture_cells(cells);
    end procedure send_and_capture;

    -- Modulated cell value: '1' for an FX carrier, '0' for FY, 'X' otherwise
    function mod_bit(c : cell_t; px, py : time) return std_logic is
    begin
      if c.n_rise < 2 or not c.uniform then
        return 'X';
      elsif c.period = px then
        return '1';
      elsif c.period = py then
        return '0';
      else
        return 'X';
      end if;
    end function mod_bit;

    -- Normal cell value: SD0 level when SD0 does not change inside the cell
    function norm_bit(c : cell_t) return std_logic is
    begin
      if c.n_trans /= 0 then
        return 'X';
      end if;
      return c.level;
    end function norm_bit;

    -- Find the frame in the decoded cells: the first '0' and the ten cells
    -- after it. Returns all 'U' when there is no complete frame.
    function find_frame(bits : std_logic_vector(0 to NCELL - 1)) return std_logic_vector is
      variable f : std_logic_vector(0 to 10) := (others => 'U');
    begin
      for s in 0 to NCELL - 11 loop
        if bits(s) = '0' then
          f := bits(s to s + 10);
          return f;
        end if;
      end loop;
      return f;
    end function find_frame;

    function to_bstring(v : std_logic_vector) return string is
      variable s : string(1 to v'length);
      variable j : integer := 1;
    begin
      for i in v'range loop
        s(j) := std_logic'image(v(i))(2);
        j := j + 1;
      end loop;
      return s;
    end function to_bstring;

    -- Transmit b in modulated mode with FX code fx and FY code fy (fx /= fy)
    -- and check the frame cell by cell against the equation.
    procedure check_mod_frame(
      constant id     : in  AlertLogIDType;
      constant fx, fy : in  integer;
      constant b      : in  std_logic_vector(7 downto 0);
      constant name   : in  string;
      variable ok     : out boolean
    ) is
      variable cells : cells_t;
      variable bits  : std_logic_vector(0 to NCELL - 1);
      variable got   : std_logic_vector(0 to 10);
    begin
      Write(CPURec, RS_F_REG, f_value('1', fy, fx));
      send_and_capture(b, cells);
      for k in 0 to NCELL - 1 loop
        bits(k) := mod_bit(cells(k), carrier(fx), carrier(fy));
      end loop;
      got := find_frame(bits);
      ok  := got = frame_bits(b);
      AffirmIf(id, ok,
               name & ": FX code " & integer'image(fx) & ", FY code " & integer'image(fy) &
               ", data " & to_hxstring(b) & ": frame cells " & to_bstring(got) &
               ", expected " & to_bstring(frame_bits(b)) &
               " (1 = FX carrier, 0 = FY carrier, X = neither)");
    end procedure check_mod_frame;

    -- FX = FY = code: SD0 = SX0·F + /SX0·F = F, so SD0 is one periodic
    -- signal for the whole frame, cell boundaries included.
    procedure check_equal_carrier(
      constant id   : in  AlertLogIDType;
      constant code : in  integer;
      constant name : in  string;
      variable ok   : out boolean
    ) is
      variable t_end, t_rise : time;
      variable n             : integer := 0;
      variable bad           : integer := 0;
      variable r             : std_logic_vector(7 downto 0);
    begin
      Write(CPURec, RS_F_REG, f_value('1', code, code));
      sync_cl0;
      Write(CPURec, RS_L_REG, RV.RandSlv(0, 255, 8));
      t_end := now + 12 * D_TX * PHI;
      loop
        wait until SD0Obs = '1' for t_end - now;
        exit when now >= t_end;
        if n > 0 and now - t_rise /= carrier(code) then
          bad := bad + 1;
        end if;
        n      := n + 1;
        t_rise := now;
      end loop;
      Read(CPURec, RS_IF_REG, r);
      ok := bad = 0 and n > 11 * D_TX / (64 * 2 ** code) and r(3) = '1';
      AffirmIf(id, ok,
               name & ": FX = FY code " & integer'image(code) & ": " &
               integer'image(n) & " SD0 periods, " & integer'image(bad) &
               " not equal to " & to_string(carrier(code)) & ", TD = " & to_string(r(3)));
    end procedure check_equal_carrier;

    -------------------------------------------------------------------------
    -- TC-LH5810-1000 : F6 = 0 gives normal serial output whatever FX and FY
    -- are (REQ-LH5810-0901). SD0 is constant inside each cell and carries
    -- the frame as levels.
    -------------------------------------------------------------------------
    procedure test_1000(id : AlertLogIDType) is
      variable cells : cells_t;
      variable bits  : std_logic_vector(0 to NCELL - 1);
      variable got   : std_logic_vector(0 to 10);
      variable b     : std_logic_vector(7 downto 0);
      variable fx, fy : integer;
    begin
      for n in 0 to 5 loop
        fx := n mod 5;
        fy := (n + 2) mod 5;
        b  := RV.RandSlv(0, 255, 8);
        Write(CPURec, RS_F_REG, f_value('0', fy, fx));
        send_and_capture(b, cells);
        for k in 0 to NCELL - 1 loop
          bits(k) := norm_bit(cells(k));
        end loop;
        got := find_frame(bits);
        AffirmIf(id, got = frame_bits(b),
                 "TC-LH5810-1000 F6=0, FX code " & integer'image(fx) & ", FY code " &
                 integer'image(fy) & ", data " & to_hxstring(b) & ": frame cells " &
                 to_bstring(got) & ", expected " & to_bstring(frame_bits(b)) &
                 " (X = SD0 changed inside the cell)");
      end loop;
    end procedure test_1000;

    -------------------------------------------------------------------------
    -- TC-LH5810-1001 : F6 = 1 gives modulated output (REQ-LH5810-0902).
    -- The frame is the one drawn on lh5810.pdf p.69: data 0x16 (cells
    -- 0 0 1 1 0 1 0 0 0 1 1 after the idle 1). Then F6 = 0 again gives
    -- normal output.
    -------------------------------------------------------------------------
    procedure test_1001(id : AlertLogIDType) is
      variable ok    : boolean;
      variable cells : cells_t;
      variable bits  : std_logic_vector(0 to NCELL - 1);
    begin
      check_mod_frame(id, 0, 1, x"16", "TC-LH5810-1001 F6=1", ok);

      Write(CPURec, RS_F_REG, f_value('0', 1, 0));
      send_and_capture(x"16", cells);
      for k in 0 to NCELL - 1 loop
        bits(k) := norm_bit(cells(k));
      end loop;
      AffirmIf(id, find_frame(bits) = frame_bits(x"16"),
               "TC-LH5810-1001 F6 back to 0: normal frame " & to_bstring(find_frame(bits)));
    end procedure test_1001;

    -------------------------------------------------------------------------
    -- TC-LH5810-1002 : F2:F0 select FX (REQ-LH5810-0903). Each code 000 to
    -- 100 with FY held at a different code.
    -------------------------------------------------------------------------
    procedure test_1002(id : AlertLogIDType) is
      variable ok : boolean;
    begin
      for fx in 0 to 4 loop
        check_mod_frame(id, fx, (fx + 2) mod 5, RV.RandSlv(1, 254, 8), "TC-LH5810-1002", ok);
      end loop;
    end procedure test_1002;

    -------------------------------------------------------------------------
    -- TC-LH5810-1003 : F5:F3 select FY (REQ-LH5810-0904).
    -------------------------------------------------------------------------
    procedure test_1003(id : AlertLogIDType) is
      variable ok : boolean;
    begin
      for fy in 0 to 4 loop
        check_mod_frame(id, (fy + 2) mod 5, fy, RV.RandSlv(1, 254, 8), "TC-LH5810-1003", ok);
      end loop;
    end procedure test_1003;

    -------------------------------------------------------------------------
    -- TC-LH5810-1004 : all 25 FX x FY pairs (REQ-LH5810-0905), with a 5x5
    -- cross coverage model. A bin is covered only when its pair passed.
    -- Pairs with FX = FY are checked as one continuous carrier.
    -------------------------------------------------------------------------
    procedure test_1004(id : AlertLogIDType) is
      variable ok : boolean;
    begin
      Cov := NewID("TC-LH5810-1004 FX x FY");
      AddCross(Cov, GenBin(0, 4), GenBin(0, 4));
      for fx in 0 to 4 loop
        for fy in 0 to 4 loop
          if fx = fy then
            check_equal_carrier(id, fx, "TC-LH5810-1004", ok);
          else
            check_mod_frame(id, fx, fy, RV.RandSlv(1, 254, 8), "TC-LH5810-1004", ok);
          end if;
          if ok then
            ICover(Cov, (fx, fy));
          end if;
        end loop;
      end loop;
      AffirmIf(id, IsCovered(Cov),
               "TC-LH5810-1004 FX x FY cross coverage " & to_string(GetCov(Cov), 1) & "%");
    end procedure test_1004;

    -------------------------------------------------------------------------
    -- TC-LH5810-1005 : SD0 = SX0·FX + /SX0·FY (REQ-LH5810-0906).
    -- FX /= FY: every cell of frames 00, FF, 55 and AA carries FX for a 1 and
    -- FY for a 0, in both orders of the two rates. FX = FY: SD0 is the
    -- common carrier across the whole frame.
    -------------------------------------------------------------------------
    procedure test_1005(id : AlertLogIDType) is
      variable ok : boolean;
      type pat_t is array (0 to 3) of std_logic_vector(7 downto 0);
      constant PATS : pat_t := (x"00", x"FF", x"55", x"AA");
    begin
      for p in PATS'range loop
        check_mod_frame(id, 1, 3, PATS(p), "TC-LH5810-1005 FX<FY", ok);
        check_mod_frame(id, 3, 1, PATS(p), "TC-LH5810-1005 FX>FY", ok);
      end loop;
      check_equal_carrier(id, 0, "TC-LH5810-1005 FX=FY", ok);
      check_equal_carrier(id, 4, "TC-LH5810-1005 FX=FY", ok);
    end procedure test_1005;


    -------------------------------------------------------------------------
    -- TC-LH5810-1507 (COV-008) : FX x FY coverage, the 25 supported pairs,
    -- in an order chosen by OSVVM intelligent coverage, with random data.
    -- FX /= FY: the frame is checked cell by cell (FX carrier for 1, FY for
    -- 0). FX = FY: SD0 must be one unbroken carrier across the frame. A bin
    -- is covered only when its check passed.
    -------------------------------------------------------------------------
    procedure test_1507(id : AlertLogIDType) is
      variable Cov7 : CoverageIDType;
      variable pt   : integer_vector(0 to 1);
      variable ok   : boolean;
      variable n    : integer;
    begin
      Cov7 := NewID("TC-LH5810-1507 FX x FY");
      AddCross(Cov7, GenBin(0, 4), GenBin(0, 4));
      n := 0;
      while not IsCovered(Cov7) and n < 60 loop
        n  := n + 1;
        pt := RandCovPoint(Cov7);
        if pt(0) = pt(1) then
          check_equal_carrier(id, pt(0), "TC-LH5810-1507", ok);
        else
          check_mod_frame(id, pt(0), pt(1), RV.RandSlv(1, 254, 8), "TC-LH5810-1507", ok);
        end if;
        if ok then
          ICover(Cov7, pt);
        end if;
      end loop;
      AffirmIf(id, IsCovered(Cov7), "TC-LH5810-1507 FX x FY coverage " & to_string(GetCov(Cov7), 1) & "%");
    end procedure test_1507;
  begin
    RV.InitSeed(seed_name("S10", SEED));
    Log("Random seed: " & seed_name("S10", SEED), ALWAYS);
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    Write(CPURec, RS_G_REG, G_TX);

    id := NewID("TC-LH5810-1000"); test_1000(id);
    id := NewID("TC-LH5810-1001"); test_1001(id);
    id := NewID("TC-LH5810-1002"); test_1002(id);
    id := NewID("TC-LH5810-1003"); test_1003(id);
    id := NewID("TC-LH5810-1004"); test_1004(id);
    id := NewID("TC-LH5810-1005"); test_1005(id);
    id := NewID("TC-LH5810-1507"); test_1507(id);

    Write(CPURec, RS_F_REG, x"00");
    Write(CPURec, RS_G_REG, x"00");
    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S10;
