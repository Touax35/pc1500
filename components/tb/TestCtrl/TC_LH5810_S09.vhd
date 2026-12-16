-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- TC_LH5810_S09 : suite section 9, serial transmission (phase 6).
--
-- Test cases TC-LH5810-900 to TC-LH5810-911, as in the test specification,
-- and the coverage case TC-LH5810-1504 (transmit data patterns).
--
-- Observable: SD0 and CL0 come in on the SD0Obs and CL0Obs ports of
-- TestCtrl_LH5810. The pin VC only answers polled queries, which cannot follow
-- a bit cell at Φ/1.
--
-- Frame decoder: after L is written, the first CL0 falling edge that samples
-- SD0 = '0' is the start bit. Cell k (k = 0..10: start, data 0..7, stop 1,
-- stop 2) is sampled 2 ns after each following CL0 falling edge. The bit
-- timing check is that consecutive samples are d * 10 ns apart, where d is the
-- divisor and 10 ns is the PHI_OS period.
--
-- Divider codes (G2:G0, components/rtl/LH5810.vhd): 000 = Φ/1, 001 = Φ/2, 010 = Φ/128,
-- 011 = Φ/256, 100 = Φ/512, 101 = Φ/1024, 110 = Φ/2048, 111 = Φ/4096.
-- There is no Φ/4, Φ/8 or Φ/16. 900 to 904 run at Φ/1 for the spec IDs. The
-- extension "EXT-LH5810-900 Φ/2" repeats 900 to 904 at Φ/2 under a name the
-- runner does not count. Its affirmations are included in the sim's total.
--
-- TD: set at the end of the second stop bit, cleared by writing L.
-------------------------------------------------------------------------------

architecture TC_LH5810_S09 of TestCtrl_LH5810 is

  signal TestDone : BarrierType;
  shared variable RV : RandomPType;

  -- PHI_OS period in ns (tbLH5810 CreateClock 10 ns)
  constant PHI_NS : integer := 10;

  -- G2:G0 divider codes
  constant CODE_1    : std_logic_vector(2 downto 0) := "000";
  constant CODE_2    : std_logic_vector(2 downto 0) := "001";
  constant CODE_128  : std_logic_vector(2 downto 0) := "010";
  constant CODE_256  : std_logic_vector(2 downto 0) := "011";
  constant CODE_512  : std_logic_vector(2 downto 0) := "100";
  constant CODE_1024 : std_logic_vector(2 downto 0) := "101";
  constant CODE_2048 : std_logic_vector(2 downto 0) := "110";
  constant CODE_4096 : std_logic_vector(2 downto 0) := "111";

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

    -- G4=1 enables CL0, G3=0 selects the internal PHI_OS source
    procedure set_divider(constant code : in std_logic_vector(2 downto 0)) is
    begin
      Write(CPURec, RS_G_REG, x"10" or ("00000" & code));
    end procedure set_divider;

    -- Next CL0 falling edge. Waits for a high level, then a low level, so
    -- that no 'event attribute is needed on the CL0Obs port.
    procedure wait_cl0_fall is
    begin
      wait until CL0Obs = '1';
      wait until CL0Obs = '0';
    end procedure wait_cl0_fall;

    -- Sample one frame after the next start bit.
    -- cells(k) is cell k; cells(0) is the start bit. timing is false if any
    -- interval between samples is not d * PHI_NS. found is false if no start
    -- bit appears within 10 CL0 falling edges.
    procedure capture_frame(
      constant d      : in  integer;
      variable cells  : out std_logic_vector(10 downto 0);
      variable timing : out boolean;
      variable found  : out boolean
    ) is
      variable t_prev : time;
      variable falls  : integer := 0;
    begin
      cells  := (others => 'X');
      timing := true;
      found  := false;

      -- Start bit: first CL0 falling edge that samples '0'
      loop
        wait_cl0_fall;
        wait for 2 ns;
        exit when SD0Obs = '0';
        falls := falls + 1;
        if falls > 10 then
          return;
        end if;
      end loop;
      cells(0) := SD0Obs;
      t_prev := now;

      -- Cells 1 to 10
      for k in 1 to 10 loop
        wait_cl0_fall;
        wait for 2 ns;
        cells(k) := SD0Obs;
        if now - t_prev /= d * PHI_NS * 1 ns then
          timing := false;
        end if;
        t_prev := now;
      end loop;

      -- One more falling edge: cell 11 is idle, and TD has been set at the
      -- end of the second stop bit
      wait_cl0_fall;
      wait for 2 ns;
      found := true;
    end procedure capture_frame;

    -- Write L, then capture the frame it starts
    procedure send_frame(
      constant data   : in  std_logic_vector(7 downto 0);
      constant d      : in  integer;
      variable cells  : out std_logic_vector(10 downto 0);
      variable timing : out boolean;
      variable found  : out boolean
    ) is
    begin
      Write(CPURec, RS_L_REG, data);
      capture_frame(d, cells, timing, found);
    end procedure send_frame;

    -- Data bits are cells 1 to 8, LSB first
    function decode_byte(cells : std_logic_vector(10 downto 0)) return std_logic_vector is
      variable b : std_logic_vector(7 downto 0);
    begin
      for i in 0 to 7 loop
        b(i) := cells(i + 1);
      end loop;
      return b;
    end function decode_byte;

    -- Pattern p: 00, FF, AA, 55, then random bytes
    function pick_pattern(p : integer) return std_logic_vector is
    begin
      case p is
        when 0      => return x"00";
        when 1      => return x"FF";
        when 2      => return x"AA";
        when 3      => return x"55";
        when others => return RV.RandSlv(0, 255, 8);
      end case;
    end function pick_pattern;

    -- TC-900 to 904 at the divider given by code.
    -- prefix & "900" & suffix is the name of each case.
    procedure run_basic(
      constant prefix : in string;
      constant suffix : in string;
      constant code   : in std_logic_vector(2 downto 0);
      constant d      : in integer
    ) is
      variable id900, id901, id902, id903, id904 : AlertLogIDType;
      variable cells  : std_logic_vector(10 downto 0);
      variable timing : boolean;
      variable found  : boolean;
      variable r      : std_logic_vector(7 downto 0);
      variable pat    : std_logic_vector(7 downto 0);
    begin
      id900 := NewID(prefix & "900" & suffix);
      id901 := NewID(prefix & "901" & suffix);
      id902 := NewID(prefix & "902" & suffix);
      id903 := NewID(prefix & "903" & suffix);
      id904 := NewID(prefix & "904" & suffix);

      set_divider(code);

      -- 900: start bit precedes the data. The decoder takes the first 0 as
      -- the start bit, so with data FF the start bit is the only 0 in the
      -- frame: a missing or misplaced start bit gives no frame or wrong data.
      send_frame(x"55", d, cells, timing, found);
      AffirmIf(id900, found and cells(0) = '0' and decode_byte(cells) = x"55",
               "start bit is 0 before the data bits (data 55)");
      send_frame(x"FF", d, cells, timing, found);
      AffirmIf(id900, found and cells(0) = '0' and decode_byte(cells) = x"FF"
                      and cells(9) = '1' and cells(10) = '1',
               "start bit is the only 0 before data FF and the stop bits");

      for p in 0 to 7 loop
        pat := pick_pattern(p);
        send_frame(pat, d, cells, timing, found);

        -- 901: eight data bits
        AffirmIf(id901, found and decode_byte(cells) = pat,
                 "data bits equal L, pattern " & to_hxstring(pat));

        -- 902: two stop bits
        AffirmIf(id902, found and cells(9) = '1' and cells(10) = '1',
                 "two stop bits, pattern " & to_hxstring(pat));

        -- 903: TD set at completion
        Read(CPURec, RS_IF_REG, r);
        AffirmIf(id903, r(3) = '1', "TD set after frame, pattern " & to_hxstring(pat));

        -- 904: writing L clears TD. Read straight after the write, before the
        -- new frame can finish, then let that frame complete.
        Write(CPURec, RS_L_REG, not pat);
        Read(CPURec, RS_IF_REG, r);
        AffirmIf(id904, r(3) = '0', "TD cleared by L write, pattern " & to_hxstring(pat));
        capture_frame(d, cells, timing, found);
      end loop;
    end procedure run_basic;

    -- TC-905 to 910: one frame at a transmission clock. Checks the frame and
    -- that bit timing is d * PHI_NS, then TD.
    procedure check_ratio(
      constant name : in string;
      constant code : in std_logic_vector(2 downto 0);
      constant d    : in integer
    ) is
      variable id     : AlertLogIDType;
      variable cells  : std_logic_vector(10 downto 0);
      variable timing : boolean;
      variable found  : boolean;
      variable r      : std_logic_vector(7 downto 0);
    begin
      id := NewID(name);
      set_divider(code);
      send_frame(x"A5", d, cells, timing, found);
      AffirmIf(id, found, "frame found at divisor " & integer'image(d));
      AffirmIf(id, found and decode_byte(cells) = x"A5" and cells(0) = '0'
                   and cells(9) = '1' and cells(10) = '1',
               "start, data 0xA5 and stop bits at divisor " & integer'image(d));
      AffirmIf(id, timing, "bit time is " & integer'image(d * PHI_NS) & " ns");
      Read(CPURec, RS_IF_REG, r);
      AffirmIf(id, r(3) = '1', "TD set at completion");
    end procedure check_ratio;

    -- TC-911: complete frames at Φ/1 for several patterns. Each frame must
    -- have start, eight data bits and two stop bits, with timing and TD.
    procedure check_integrity is
      variable id     : AlertLogIDType;
      variable cells  : std_logic_vector(10 downto 0);
      variable timing : boolean;
      variable found  : boolean;
      variable r      : std_logic_vector(7 downto 0);
      variable pat    : std_logic_vector(7 downto 0);
    begin
      id := NewID("TC-LH5810-911");
      set_divider(CODE_1);
      for p in 0 to 7 loop
        pat := pick_pattern(p);
        send_frame(pat, 1, cells, timing, found);
        AffirmIf(id, found and decode_byte(cells) = pat and cells(0) = '0'
                     and cells(9) = '1' and cells(10) = '1' and timing,
                 "complete frame, pattern " & to_hxstring(pat));
        Read(CPURec, RS_IF_REG, r);
        AffirmIf(id, r(3) = '1', "TD set after complete frame, pattern " & to_hxstring(pat));
      end loop;
    end procedure check_integrity;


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

    -- TC-LH5810-1504 (COV-005) : transmit data pattern coverage at Φ/1.
    -- Each frame must have the start bit, the byte LSB first, two stop bits
    -- and the bit timing, and TD must be set. Same models as TC-1503.
    procedure test_1504 is
      variable id : AlertLogIDType;
      variable CovPat, CovBit : CoverageIDType;
      variable cells  : std_logic_vector(10 downto 0);
      variable timing, found, ok : boolean;
      variable b, r : std_logic_vector(7 downto 0);
    begin
      id := NewID("TC-LH5810-1504");
      CovPat := NewID("TC-LH5810-1504 TX pattern");
      AddBins(CovPat, GenBin(0, 19));
      CovBit := NewID("TC-LH5810-1504 TX bit x value");
      AddCross(CovBit, GenBin(0, 7), GenBin(0, 1));
      set_divider(CODE_1);
      for p in 0 to 27 loop
        b := cov_pattern(p);
        send_frame(b, 1, cells, timing, found);
        Read(CPURec, RS_IF_REG, r);
        ok := found and decode_byte(cells) = b and cells(0) = '0' and cells(9) = '1'
              and cells(10) = '1' and timing and r(3) = '1';
        AffirmIf(id, ok, "TC-LH5810-1504 pattern " & integer'image(p) & ": byte " & to_hxstring(b) &
                 ", decoded " & to_hxstring(decode_byte(cells)) & ", TD = " & to_string(r(3)));
        if ok then
          if p <= 19 then
            ICover(CovPat, p);
          end if;
          for i in 0 to 7 loop
            if b(i) = '1' then ICover(CovBit, (i, 1)); else ICover(CovBit, (i, 0)); end if;
          end loop;
        end if;
      end loop;
      AffirmIf(id, IsCovered(CovPat), "TC-LH5810-1504 representative patterns " & to_string(GetCov(CovPat), 1) & "%");
      AffirmIf(id, IsCovered(CovBit), "TC-LH5810-1504 every data bit 0 and 1 " & to_string(GetCov(CovBit), 1) & "%");
    end procedure test_1504;
  begin
    RV.InitSeed(seed_name("S09", SEED));
    Log("Random seed: " & seed_name("S09", SEED), ALWAYS);

    -- Wait for reset to be released and some stabilization time
    WaitForClock(CPURec, 2);
    wait until nReset = '1';
    WaitForClock(CPURec, 2);

    -- Spec cases 900 to 904 at Φ/1
    run_basic("TC-LH5810-", "", CODE_1, 1);

    -- Spec cases 905 to 910: transmission clock Φ/128 to Φ/4096
    check_ratio("TC-LH5810-905", CODE_128, 128);
    check_ratio("TC-LH5810-906", CODE_256, 256);
    check_ratio("TC-LH5810-907", CODE_512, 512);
    check_ratio("TC-LH5810-908", CODE_1024, 1024);
    check_ratio("TC-LH5810-909", CODE_2048, 2048);
    check_ratio("TC-LH5810-910", CODE_4096, 4096);

    -- Spec case 911: complete frame integrity at Φ/1
    check_integrity;

    -- Coverage case 1504: transmit data patterns
    test_1504;

    -- Extension: 900 to 904 at Φ/2 (not counted by the runner)
    run_basic("EXT-LH5810-", " Φ/2", CODE_2, 2);

    WaitForBarrier(TestDone);
    wait;
  end process LH5810Proc;

end architecture TC_LH5810_S09;
