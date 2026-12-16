-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S08 : suite section 8, serial data reception (phase 7).
--
-- Test cases TC-LH5810-800 to TC-LH5810-807, as in the test specification,
-- and the coverage case TC-LH5810-1503 (receive data patterns).
-- Reference: lh5810.pdf p.76-77 (section 3-4-3) and the SD1/CL1 setup and
-- hold timing on p.83.
--
-- Stimulus: vcUartTX drives SD1 and CL1 (StreamTxRec). A frame is ten bit
-- cells of four quarter periods Q. With T0 the time the frame starts:
--   T0          CL1 rises (SD1 still idle)
--   T0 + Q      SD1 falls: start bit
--   T0 + 4Q     CL1 rises in the start bit: the receiver enters receive mode
--   T0 + 8Q ... T0 + 36Q   eight CL1 rising edges that sample data 0 to 7
--   T0 + 37Q    SD1 returns to 1: stop bit
--   T0 + 40Q    end of the frame
-- Data bit k is on SD1 from T0 + (4k + 5)Q, and its CL1 falling edge is at
-- T0 + (4k + 6)Q.
--
-- SerialProc sends the frames, so that the test process can read IF and U
-- while a frame is on the wire. The test process reads at offsets from T0
-- that are at least Q/2 (about 1 us) away from any edge. A CPU read and the
-- transmitter's clock alignment take a few 10 ns cycles.
--
-- RD is IF bit 2. It is cleared only by reading U (RS=0101); the PDF
-- defines no write to U. Per the PDF p.77 diagram RD is undefined during the
-- start bit and low during the eight data bits, so RD is not checked between
-- T0 + Q and T0 + 4Q.
--
-- Transmitter modes (Param of Send, see vcUartTX): normal frame, glitch
-- frame (data inverted around each CL1 falling edge) and idle clocks (ten
-- CL1 cycles with SD1 = 1).
-------------------------------------------------------------------------------

architecture TC_LH5810_S08 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  -- Quarter of a bit cell (vcUartTX BAUD_PERIOD = 8.68 us)
  constant Q : time := 8.68 us / 4;

  -- vcUartTX modes
  constant MODE_NORMAL : std_logic_vector(1 downto 0) := "00";
  constant MODE_GLITCH : std_logic_vector(1 downto 0) := "01";
  constant MODE_IDLE   : std_logic_vector(1 downto 0) := "10";

  -- Request from the test process to SerialProc
  type ByteArray is array (0 to 1) of std_logic_vector(7 downto 0);
  signal TxReq   : integer := 0;       -- incremented to start a request
  signal TxDone  : integer := 0;       -- incremented when the request is sent
  signal TxBytes : ByteArray := (others => x"00");
  signal TxCount : integer range 1 to 2 := 1;
  signal TxMode  : std_logic_vector(1 downto 0) := MODE_NORMAL;

begin

  ControlProc : process
  begin
    SetTestName("S08_Serial_Reception");
    wait until nReset = '1';
    WaitForBarrier(TestDone, 100 ms);
    EndOfTestReports;
    std.env.stop;
    wait;
  end process ControlProc;

  -------------------------------------------------------------------------
  -- Sends TxCount frames back to back for each request
  -------------------------------------------------------------------------
  SerialProc : process
  begin
    wait on TxReq;
    for i in 0 to TxCount - 1 loop
      Send(StreamTxRec, TxBytes(i), TxMode);
    end loop;
    TxDone <= TxDone + 1;
  end process SerialProc;

  LH5810Proc : process
    variable id : AlertLogIDType;

    -- Start one or two frames. t0 is the time the first frame starts.
    procedure start_frames(
      constant b0   : in  std_logic_vector(7 downto 0);
      constant b1   : in  std_logic_vector(7 downto 0);
      constant n    : in  integer;
      constant mode : in  std_logic_vector(1 downto 0);
      variable t0   : out time
    ) is
    begin
      TxBytes <= (b0, b1);
      TxCount <= n;
      TxMode  <= mode;
      TxReq   <= TxReq + 1;
      t0 := now;
    end procedure start_frames;

    procedure start_frame(
      constant b    : in  std_logic_vector(7 downto 0);
      constant mode : in  std_logic_vector(1 downto 0);
      variable t0   : out time
    ) is
    begin
      start_frames(b, x"00", 1, mode, t0);
    end procedure start_frame;

    -- Wait until the frames of the last request are sent, then one more
    -- quarter period
    procedure wait_sent is
      variable target : integer;
    begin
      target := TxReq;
      if TxDone /= target then
        wait until TxDone = target;
      end if;
      wait for Q;
    end procedure wait_sent;

    -- Send one frame and wait for its end
    procedure send_frame(
      constant b    : in std_logic_vector(7 downto 0);
      constant mode : in std_logic_vector(1 downto 0)
    ) is
      variable t0 : time;
    begin
      start_frame(b, mode, t0);
      wait for 0 ns;
      wait_sent;
    end procedure send_frame;

    -- Wait until quarters * Q after t0. tenths adds tenths of Q.
    procedure wait_to(
      constant t0     : in time;
      constant tenths : in integer
    ) is
    begin
      wait for (t0 + tenths * (Q / 10)) - now;
    end procedure wait_to;

    procedure read_rd(variable rd : out std_logic) is
      variable r : std_logic_vector(7 downto 0);
    begin
      Read(CPURec, RS_IF_REG, r);
      rd := r(2);
    end procedure read_rd;

    procedure check_rd(
      constant id       : in AlertLogIDType;
      constant expected : in std_logic;
      constant msg      : in string
    ) is
      variable rd : std_logic;
    begin
      read_rd(rd);
      AffirmIf(id, rd = expected, msg & ": RD = " & to_string(rd) &
               ", expected " & to_string(expected));
    end procedure check_rd;

    procedure check_u(
      constant id       : in AlertLogIDType;
      constant expected : in std_logic_vector(7 downto 0);
      constant msg      : in string
    ) is
      variable r : std_logic_vector(7 downto 0);
    begin
      Read(CPURec, RS_U_READ, r);
      AffirmIfEqual(id, r, expected, msg);
    end procedure check_u;

    -- Reading U is the only way to clear RD
    procedure clear_rd is
      variable r : std_logic_vector(7 downto 0);
    begin
      Read(CPURec, RS_U_READ, r);
    end procedure clear_rd;

    -- Pattern p: 00, FF, AA, 55, then random bytes
    impure function pick_pattern(p : integer) return std_logic_vector is
    begin
      case p is
        when 0      => return x"00";
        when 1      => return x"FF";
        when 2      => return x"AA";
        when 3      => return x"55";
        when others => return RV.RandSlv(0, 255, 8);
      end case;
    end function pick_pattern;

    -----------------------------------------------------------------------
    -- TC-LH5810-800 : start detection. The receiver stays idle while SD1 is
    -- 1, with or without CL1 clocks, and enters receive mode after SD1
    -- changes from 1 to 0.
    -----------------------------------------------------------------------
    procedure test_800(id : AlertLogIDType) is
      variable t0 : time;
    begin
      -- CL1 clocks with SD1 = 1 do not start a reception
      clear_rd;
      send_frame(x"00", MODE_IDLE);
      check_rd(id, '0', "after CL1 clocks with SD1 = 1");

      send_frame(x"5A", MODE_NORMAL);
      check_rd(id, '1', "after a frame");
      send_frame(x"00", MODE_IDLE);
      check_rd(id, '1', "after a frame, then CL1 clocks with SD1 = 1");
      check_u(id, x"5A", "U is unchanged by CL1 clocks with SD1 = 1");

      -- RD = 1 marks the idle receiver. It stays 1 on the first CL1 rising
      -- edge, where SD1 is still 1, and is 0 once the receiver has entered
      -- receive mode.
      send_frame(x"C3", MODE_NORMAL);
      check_rd(id, '1', "before the next frame");
      start_frame(x"3C", MODE_NORMAL, t0);
      wait_to(t0, 5);
      check_rd(id, '1', "after a CL1 rising edge with SD1 = 1");
      wait_to(t0, 60);
      check_rd(id, '0', "after SD1 1 to 0 and the next CL1 clock");
      wait_sent;
      check_rd(id, '1', "at the end of the frame");
      check_u(id, x"3C", "byte received after start detection");
    end procedure test_800;

    -----------------------------------------------------------------------
    -- TC-LH5810-801 : SD1 is sampled on CL1 rising edges. In a glitch frame
    -- SD1 is inverted around every data-bit CL1 falling edge, so a receiver
    -- that samples on the falling edge reads the inverted byte.
    -----------------------------------------------------------------------
    procedure test_801(id : AlertLogIDType) is
      variable pat : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 9 loop
        pat := pick_pattern(p);
        send_frame(pat, MODE_GLITCH);
        check_u(id, pat, "SD1 inverted around CL1 falling edges, pattern " & to_hxstring(pat));
      end loop;
    end procedure test_801;

    -----------------------------------------------------------------------
    -- TC-LH5810-802 : eight data bits, LSB first.
    -----------------------------------------------------------------------
    procedure test_802(id : AlertLogIDType) is
      variable pat : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 11 loop
        pat := pick_pattern(p);
        send_frame(pat, MODE_NORMAL);
        check_rd(id, '1', "after pattern " & to_hxstring(pat));
        check_u(id, pat, "eight data bits, pattern " & to_hxstring(pat));
      end loop;
      -- Bit order: one bit set, then one bit clear, in each position
      for i in 0 to 7 loop
        pat := (others => '0');
        pat(i) := '1';
        send_frame(pat, MODE_NORMAL);
        check_u(id, pat, "bit " & to_string(i) & " set");
        send_frame(not pat, MODE_NORMAL);
        check_u(id, not pat, "bit " & to_string(i) & " clear");
      end loop;
    end procedure test_802;

    -----------------------------------------------------------------------
    -- TC-LH5810-803 : the received byte is stored in U when the eighth data
    -- bit is received. U keeps the previous byte until then.
    -----------------------------------------------------------------------
    procedure test_803(id : AlertLogIDType) is
      variable t0 : time;
      variable a, b : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 5 loop
        a := pick_pattern(p + 4);
        b := not a;
        send_frame(a, MODE_NORMAL);
        check_u(id, a, "U holds the received byte " & to_hxstring(a));
        check_u(id, a, "U is unchanged by a second read");

        start_frame(b, MODE_NORMAL, t0);
        wait_to(t0, 345);
        check_u(id, a, "U keeps the previous byte after seven data bits");
        wait_to(t0, 365);
        check_u(id, b, "U holds the new byte " & to_hxstring(b) & " after the eighth data bit");
        wait_sent;
        check_u(id, b, "U holds the new byte at the end of the frame");
      end loop;
    end procedure test_803;

    -----------------------------------------------------------------------
    -- TC-LH5810-804 : RD is set when the eighth data bit is received, not
    -- before and not one clock later.
    -----------------------------------------------------------------------
    procedure test_804(id : AlertLogIDType) is
      variable t0  : time;
      variable pat : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 5 loop
        pat := pick_pattern(p);
        clear_rd;
        check_rd(id, '0', "before the frame");
        start_frame(pat, MODE_NORMAL, t0);
        wait_to(t0, 345);
        check_rd(id, '0', "after seven data bits, pattern " & to_hxstring(pat));
        wait_to(t0, 365);
        check_rd(id, '1', "after the eighth data bit, pattern " & to_hxstring(pat));
        wait_sent;
        check_rd(id, '1', "at the end of the frame, pattern " & to_hxstring(pat));
      end loop;
    end procedure test_804;

    -----------------------------------------------------------------------
    -- TC-LH5810-805 : stop bit. One stop bit at 1 after the eighth data bit
    -- completes the frame: a second frame that follows it directly is
    -- received. A longer idle time (two or more stop bits) is accepted too.
    -- The PDF gives no receive stop-bit count (specification, open point 1).
    -----------------------------------------------------------------------
    procedure test_805(id : AlertLogIDType) is
      variable t0 : time;
      variable a, b : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 5 loop
        a := pick_pattern(p);
        b := pick_pattern(p + 4);

        -- Two frames back to back: one stop bit between them
        clear_rd;
        start_frames(a, b, 2, MODE_NORMAL, t0);
        wait_to(t0, 385);
        check_rd(id, '1', "first frame complete during its stop bit");
        check_u(id, a, "first of two frames, one stop bit, " & to_hxstring(a));
        wait_sent;
        check_rd(id, '1', "second frame complete");
        check_u(id, b, "second of two frames, one stop bit, " & to_hxstring(b));

        -- Idle time of one more bit cell: two stop bits
        send_frame(a, MODE_NORMAL);
        wait for 4 * Q;
        send_frame(b, MODE_NORMAL);
        check_rd(id, '1', "frame after two stop bits complete");
        check_u(id, b, "frame after two stop bits, " & to_hxstring(b));
      end loop;
    end procedure test_805;

    -----------------------------------------------------------------------
    -- TC-LH5810-806 : reading U clears RD. Reading IF does not.
    -----------------------------------------------------------------------
    procedure test_806(id : AlertLogIDType) is
      variable pat : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 5 loop
        pat := pick_pattern(p);
        send_frame(pat, MODE_NORMAL);
        check_rd(id, '1', "after reception");
        check_rd(id, '1', "after a read of IF");
        check_u(id, pat, "U read returns the received byte " & to_hxstring(pat));
        check_rd(id, '0', "after the U read");
        wait for 8 * Q;
        check_rd(id, '0', "two bit times after the U read");
      end loop;
    end procedure test_806;

    -----------------------------------------------------------------------
    -- TC-LH5810-807 : RD lifecycle. With RD = 1, a new frame resets RD for
    -- the eight data bits, and RD is 1 again at completion.
    -----------------------------------------------------------------------
    procedure test_807(id : AlertLogIDType) is
      variable t0  : time;
      variable pat : std_logic_vector(7 downto 0);
    begin
      for p in 0 to 5 loop
        pat := pick_pattern(p);
        send_frame(not pat, MODE_NORMAL);
        check_rd(id, '1', "RD established before the new frame");

        start_frame(pat, MODE_NORMAL, t0);
        -- One read in each data bit, at its CL1 falling edge
        for k in 0 to 7 loop
          wait_to(t0, (4 * k + 6) * 10);
          check_rd(id, '0', "during data bit " & to_string(k) & ", pattern " & to_hxstring(pat));
        end loop;
        wait_to(t0, 365);
        check_rd(id, '1', "at completion, pattern " & to_hxstring(pat));
        wait_sent;
        check_u(id, pat, "byte of the new frame");
      end loop;
    end procedure test_807;


    -- Coverage pattern p: 0 00, 1 FF, 2 AA, 3 55, 4-11 walking one,
    -- 12-19 walking zero, 20-27 random
    impure function cov_pattern(p : integer) return std_logic_vector is
      variable v : std_logic_vector(7 downto 0);
    begin
      case p is
        when 0        => v := x"00";
        when 1        => v := x"FF";
        when 2        => v := x"AA";
        when 3        => v := x"55";
        when 4 to 11  => v := (others => '0'); v(p - 4)  := '1';
        when 12 to 19 => v := (others => '1'); v(p - 12) := '0';
        when others   => v := RV.RandSlv(0, 255, 8);
      end case;
      return v;
    end function cov_pattern;

    -----------------------------------------------------------------------
    -- TC-LH5810-1503 (COV-004) : receive data pattern coverage. Each byte
    -- is received as a normal frame; RD must be set and U must hold the
    -- byte. Models (sampled only when the check passed): the 20
    -- representative patterns, and data bit x value (16 bins). 8 random
    -- bytes follow the representative ones.
    -----------------------------------------------------------------------
    procedure test_1503(id : AlertLogIDType) is
      variable CovPat, CovBit : CoverageIDType;
      variable b, r : std_logic_vector(7 downto 0);
      variable rd   : std_logic;
    begin
      CovPat := NewID("TC-LH5810-1503 RX pattern");
      AddBins(CovPat, GenBin(0, 19));
      CovBit := NewID("TC-LH5810-1503 RX bit x value");
      AddCross(CovBit, GenBin(0, 7), GenBin(0, 1));
      clear_rd;
      for p in 0 to 27 loop
        b := cov_pattern(p);
        send_frame(b, MODE_NORMAL);
        read_rd(rd);
        Read(CPURec, RS_U_READ, r);
        AffirmIf(id, rd = '1' and r = b, "TC-LH5810-1503 pattern " & integer'image(p) &
                 ": sent " & to_hxstring(b) & ", U = " & to_hxstring(r) & ", RD = " & to_string(rd));
        if rd = '1' and r = b then
          if p <= 19 then
            ICover(CovPat, p);
          end if;
          for i in 0 to 7 loop
            if b(i) = '1' then ICover(CovBit, (i, 1)); else ICover(CovBit, (i, 0)); end if;
          end loop;
        end if;
      end loop;
      AffirmIf(id, IsCovered(CovPat), "TC-LH5810-1503 representative patterns " & to_string(GetCov(CovPat), 1) & "%");
      AffirmIf(id, IsCovered(CovBit), "TC-LH5810-1503 every data bit 0 and 1 " & to_string(GetCov(CovBit), 1) & "%");
    end procedure test_1503;
  begin
    RV.InitSeed(seed_name("S08", SEED));
    Log("Random seed: " & seed_name("S08", SEED), ALWAYS);

    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    id := NewID("TC-LH5810-800"); test_800(id);
    id := NewID("TC-LH5810-801"); test_801(id);
    id := NewID("TC-LH5810-802"); test_802(id);
    id := NewID("TC-LH5810-803"); test_803(id);
    id := NewID("TC-LH5810-804"); test_804(id);
    id := NewID("TC-LH5810-805"); test_805(id);
    id := NewID("TC-LH5810-806"); test_806(id);
    id := NewID("TC-LH5810-807"); test_807(id);
    id := NewID("TC-LH5810-1503"); test_1503(id);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S08;
