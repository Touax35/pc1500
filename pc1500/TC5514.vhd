----------------------------------------------------------------------------------
-- Entity/architecture : TC5514 / rtl
-- File                : T5810/pc1500/TC5514.vhd
-- Purpose             : SIMULATION MODEL of the Toshiba TC5514AP/APL
--                       (1024 words x 4 bits, CMOS static RAM, 5 V).
--
-- IMPORTANT - THIS IS NOT SYNTHESISABLE RTL
-- ------------------------------------------
-- Behavioural simulation model. It reproduces what the TC5514 does when
-- driven by a testbench or by the PC-1500 system model.
--   * The storage is a VHDL signal array of 1024 entries. Real hardware is a
--     6-transistor cell matrix; the simulator simply stores values.
--   * Writes are level-sensitive: while the write strobes are asserted the
--     addressed word follows the data bus. The datasheet requires the address
--     to stay valid until the end of the write (tAW, write cycle 1 and 2), so
--     a change of the address during an active write is reported (addr_guard).
--   * No timing is modelled. Read access (tACC, 200/300 ns), write pulse
--     width (tWP, 120/150 ns), set-up and hold times are NOT applied.
--   * Undefined inputs ('U', 'X', 'Z', 'W', '-') are handled explicitly with
--     assertions and simulation-only 'X' values. Real hardware has no 'X'.
--   * The initial contents (all zeros) are a simulation convention, not a
--     hardware power-on state.
--   * Assertions (assert ... severity error) are simulation diagnostics only;
--     they are ignored by synthesis.
--
-- DATASHEET REFERENCE
-- ----------------------------------------------------------------------------
--   Toshiba "TC5514AP-2/-3, TC5514APL-2/-3" data sheet, file
--   Technical_Reference_Manuals/datasheet/TC5514P.pdf (scanned, 8 pages):
--     p.203  Description, features, pin connection, pin names, block diagram
--     p.204  Maximum ratings, recommended DC operating conditions,
--            DC characteristics, capacitance
--     p.205  AC characteristics: read cycle and write cycle timing tables
--     p.206  Timing waveforms: read cycle, write cycle 1 (R/W controlled),
--            write cycle 2 (CE controlled), with notes
--
-- SIGNAL CONVENTIONS
-- ----------------------------------------------------------------------------
--   Name  Datasheet  Direction  Meaning
--   ----  ---------  ---------  -----------------------------------------------
--   A     A0..A9     in         10-bit address (A(0) is the least significant bit).
--   IO    I/O1..I/O4 inout      4-bit bidirectional data bus (IO(0) = I/O1).
--   CSn   CE         in         Chip enable, ACTIVE LOW. '0' = selected.
--   RW    R/W        in         Read/write. '1' = read, '0' = write.
--
--   The datasheet pin is "R/W" and is NOT active low: '1' = read. The name RW
--   therefore matches the datasheet. This is different from the HM6116 model,
--   which uses WEn because its pin is an active-low WE.
--
--   There is no output-enable pin on the TC5514. The data outputs are enabled
--   by CE low and R/W high alone (datasheet "Note 1" on the read cycle). An
--   earlier version of this model had an OEn input that the chip does not have.
--
-- TRUTH TABLE (derived from datasheet p.205-206 timing and notes)
-- ----------------------------------------------------------------------------
--     CE  R/W  | Mode   | IO (this model)
--     ----------+--------+-----------------------------------
--      H   x   | Not selected   | 'Z' (released)
--      L   H   | Read           | memory data (driven)
--      L   L   | Write          | 'Z' (released), data comes from the bus
--
--   Datasheet note 2 (write cycle 2): if CE goes low at the same time as R/W
--   goes low, the output buffers stay in high impedance. This model releases
--   IO whenever R/W is low, which matches.
--
-- ORGANISATION
-- ----------------------------------------------------------------------------
--   * ram      : storage array, 1024 locations of 4 bits.
--   * addr     : integer index of the addressed location (0..1023).
--   * addr_ok  : TRUE when every address bit is '0' or '1'.
--   * data_in  : copy of IO, used by the write process.
--   * data_out : contents of the addressed location, driven to IO on a read.
--
-- PORT / CONCURRENT SIGNAL ASSIGNMENTS
-- ----------------------------------------------------------------------------
--   addr    <= addr_index(A);   -- integer index, 0 if A is undefined
--   addr_ok <= is_known(A);     -- TRUE when A has no undefined bits
--   data_in <= IO;              -- write data as seen on the bus
--
-- DEVIATIONS FROM THE DATASHEET (summary)
-- ----------------------------------------------------------------------------
--   1. No timing (see above).
--   2. Writes are level-sensitive and do not capture the address at the
--      trailing edge of R/W or CE. An address change during a write is
--      reported (addr_guard) but not prevented.
--   3. Undefined address during a read drives 'X' onto IO (not defined by the
--      datasheet).
--   4. Undefined address during a write is reported and the write is
--      suppressed (not defined by the datasheet).
--   5. Power, data-retention (VDH, 2.0 V) and standby behaviour are not
--      modelled.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;   -- std_logic type and its values
use IEEE.NUMERIC_STD.ALL;      -- unsigned type and to_integer conversion

entity TC5514 is
    port (
        -- 10-bit address bus, A(9) is the most significant bit.
        -- Datasheet pins A0..A9. Address range 0..1023.
        A   : in    std_logic_vector(9 downto 0);

        -- 4-bit bidirectional data bus. Datasheet pins I/O1..I/O4.
        -- Driven by the model only during a read; otherwise 'Z' (released).
        IO  : inout std_logic_vector(3 downto 0);

        -- Chip enable, ACTIVE LOW. '0' = selected. Datasheet pin CE.
        CSn : in    std_logic;

        -- Read/write. '1' = read, '0' = write. Datasheet pin R/W.
        RW  : in    std_logic
    );
end entity TC5514;

architecture rtl of TC5514 is

    -- Memory definition ------------------------------------------------------
    -- One entry per word. ram(i) holds the 4-bit value stored at address i.
    type ram_t is array (natural range <>) of std_logic_vector(3 downto 0);
    signal ram : ram_t(0 to 1023) := (others => (others => '0'));

    -- Helper functions -------------------------------------------------------

    -- is_known
    -- TRUE only if every bit of v is '0' or '1'.
    function is_known (v : std_logic_vector) return boolean is
    begin
        for i in v'range loop
            if v(i) /= '0' and v(i) /= '1' then
                return false;
            end if;
        end loop;
        return true;
    end function is_known;

    -- addr_index
    -- Address as an integer. Returns 0 for an undefined address; callers must
    -- check addr_ok before using the result.
    function addr_index (v : std_logic_vector) return natural is
    begin
        if is_known(v) then
            return to_integer(unsigned(v));
        else
            return 0;
        end if;
    end function addr_index;

    -- Internal signals -------------------------------------------------------
    signal addr      : natural range 0 to 1023;      -- decoded address index
    signal addr_ok   : boolean;                      -- address is fully defined
    signal data_in   : std_logic_vector(3 downto 0); -- copy of the IO bus
    signal data_out  : std_logic_vector(3 downto 0); -- addressed memory word

begin

    -------------------------------------------------------------------------
    -- Concurrent address decode and bus sampling (simulation conveniences).
    -------------------------------------------------------------------------
    addr    <= addr_index(A);   -- integer index, 0 if A is undefined
    addr_ok <= is_known(A);     -- TRUE when A has no undefined bits
    data_in <= IO;              -- write data as seen on the bus

    -------------------------------------------------------------------------
    -- Write process  (write_proc)
    --
    -- Purpose : store the bus value into the addressed word while a write
    --           cycle is active.
    -- Active  : CSn = '0' AND RW = '0' (write).
    -- Level-sensitive: while active, every change of IO or A
    --           re-writes the addressed word. The value left in ram is the
    --           bus value at the moment RW or CE returns high.
    -- Undefined address: an error is reported and the write is suppressed.
    --
    -- The process reads A directly, NOT the derived signals addr and addr_ok.
    -- addr and addr_ok are updated one delta cycle after A. If this process
    -- used them, a testbench that changes A and the strobes in the same delta
    -- could write to the old address (a simulation race, found in testing).
    --
    -- Sensitivity list: CSn, RW, IO, A.
    -------------------------------------------------------------------------
    write_proc : process(CSn, RW, IO, A)
    begin
        if CSn = '0' and RW = '0' then
            assert is_known(A)
                report "TC5514: write cycle with undefined address (A contains U/X/Z/W/-); write suppressed"
                severity error;

            if is_known(A) then
                ram(addr_index(A)) <= IO;
            end if;
        end if;
    end process write_proc;

    -------------------------------------------------------------------------
    -- Address guard  (addr_guard)
    --
    -- Purpose : report a violation of the datasheet requirement that the
    --           address stays valid until the end of the write (tAW).
    -- Trigger : any change of A.
    -- Action  : if a write is active at that moment, report an error.
    --
    -- The write is NOT suppressed here. write_proc still writes into the new
    -- address. The error tells the user that the address changed during a
    -- write, which corrupts memory on the real device.
    -- See the HM6116 model header for the same reasoning.
    -------------------------------------------------------------------------
    addr_guard : process(A)
    begin
        if CSn = '0' and RW = '0' then
            assert false
                report "TC5514: address changed during write cycle (tAW violation); level-sensitive write may land on the wrong location"
                severity error;
        end if;
    end process addr_guard;

    -------------------------------------------------------------------------
    -- Read path  (data_out)
    --
    -- Defined address  : data_out = ram(addr).
    -- Undefined address: data_out = 'X' on all bits (visible on the bus).
    -------------------------------------------------------------------------
    data_out <= ram(addr) when addr_ok else (others => 'X');

    -------------------------------------------------------------------------
    -- Tri-state control  (bus driver)
    --
    -- Drive   : CSn = '0' AND RW = '1' (chip selected, read).
    -- Release : otherwise IO = 'Z', so an external driver can own the bus
    --           during a write without contention.
    -------------------------------------------------------------------------
    IO <= data_out when (CSn = '0' and RW = '1')
          else (others => 'Z');

end architecture rtl;
