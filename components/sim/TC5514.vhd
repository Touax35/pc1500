-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : TC5514 / rtl
-- File                : components/sim/TC5514.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Toshiba TC5514 SRAM (1K x 4).
-- Documentation       : components/doc/TC5514.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : components/tb/tb_chips.vhd (TC5514 section)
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
    -- Split data bus, as in the synthesisable core components/rtl/TC5514.vhd.
    -- The simulation model keeps the datasheet inout port IO and maps it
    -- onto DI (write data in), DO (read data out) and DOE (drive enable).
    signal DI        : std_logic_vector(3 downto 0); -- write data, copy of IO
    signal DO        : std_logic_vector(3 downto 0); -- addressed memory word
    signal DOE       : std_logic;                    -- '1' = drive IO

begin

    -------------------------------------------------------------------------
    -- Concurrent address decode and bus sampling (simulation conveniences).
    -------------------------------------------------------------------------
    addr    <= addr_index(A);   -- integer index, 0 if A is undefined
    addr_ok <= is_known(A);     -- TRUE when A has no undefined bits
    DI      <= IO;              -- write data as seen on the bus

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
                ram(addr_index(A)) <= IO;   -- IO == DI (read directly: no delta lag)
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
    -- Read path  (DO)
    --
    -- Defined address  : DO = ram(addr).
    -- Undefined address: DO = 'X' on all bits (visible on the bus).
    -------------------------------------------------------------------------
    -- Same as the core (DO <= ram(A)), plus X on an undefined address.
    DO <= ram(addr) when addr_ok else (others => 'X');

    -------------------------------------------------------------------------
    -- Tri-state control  (DOE, bus driver)
    --
    -- Drive   : CSn = '0' AND RW = '1' (chip selected, read).
    -- Release : otherwise IO = 'Z', so an external driver can own the bus
    --           during a write without contention.
    -------------------------------------------------------------------------
    -- Core: DOE <= '1' when CSn = '0' and RW = '1'. Here DOE gates IO.
    DOE <= '1' when (CSn = '0' and RW = '1') else '0';
    IO  <= DO when DOE = '1' else (others => 'Z');

end architecture rtl;
