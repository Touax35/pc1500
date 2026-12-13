-- SPDX-License-Identifier: GPL-3.0-or-later
----------------------------------------------------------------------------------
-- Entity/architecture : HM6116 / rtl
-- File                : T5810/pc1500/HM6116.vhd
-- Purpose             : SIMULATION MODEL (not RTL) of the Hitachi HM6116 SRAM (2K x 8).
-- Documentation       : T5810/pc1500/doc/HM6116.md
--                       (behaviour, truth table, datasheet page references,
--                       deviations from the datasheet)
-- Testbench           : T5810/pc1500/tb/tb_hm6116.vhd
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;   -- std_logic type and its values
use IEEE.NUMERIC_STD.ALL;      -- unsigned type and to_integer conversion

entity HM6116 is
    port (
        -- 11-bit address bus, A(10) is the most significant bit.
        -- Datasheet pins A0..A10. Address range 0..2047.
        A   : in    std_logic_vector(10 downto 0);

        -- 8-bit bidirectional data bus. Datasheet pins I/O1..I/O8.
        -- Driven by the model only during a read; otherwise 'Z' (released).
        IO  : inout std_logic_vector(7 downto 0);

        -- Chip select, ACTIVE LOW. '0' = the chip is selected.
        -- Datasheet pin CS.
        CSn : in    std_logic;

        -- Output enable, ACTIVE LOW. '0' = drive the data bus during a read.
        -- Datasheet pin OE.
        OEn : in    std_logic;

        -- Write enable, ACTIVE LOW. '0' = write cycle, '1' = read cycle.
        -- Datasheet pin WE. Renamed from "RW" (see header).
        WEn : in    std_logic
    );
end entity HM6116;

architecture rtl of HM6116 is

    -- Memory definition ------------------------------------------------------
    -- One entry per word. ram(i) holds the 8-bit value stored at address i.
    -- Initial value: all zeros. This is a simulation convention; real SRAM
    -- contents are undefined after power-on.
    type ram_t is array (natural range <>) of std_logic_vector(7 downto 0);
    signal ram : ram_t(0 to 2047) := (others => (others => '0'));

    -- Helper functions -------------------------------------------------------

    -- is_known
    -- Returns TRUE only if every bit of v is '0' or '1'.
    -- Returns FALSE if any bit is 'U', 'X', 'Z', 'W', 'L', 'H' or '-'.
    -- Used to guard address decoding and writes against undefined inputs.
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
    -- Converts a std_logic_vector address to an integer index 0..2047.
    -- If the address is undefined, returns 0. The caller MUST check addr_ok
    -- before using the result; index 0 is not meaningful for an undefined
    -- address, it is only a placeholder that avoids a conversion error.
    function addr_index (v : std_logic_vector) return natural is
    begin
        if is_known(v) then
            return to_integer(unsigned(v));
        else
            return 0;
        end if;
    end function addr_index;

    -- Internal signals -------------------------------------------------------
    signal addr      : natural range 0 to 2047;      -- decoded address index
    signal addr_ok   : boolean;                      -- address is fully defined
    signal data_out  : std_logic_vector(7 downto 0); -- addressed memory word
    signal data_in   : std_logic_vector(7 downto 0); -- copy of the IO bus

begin

    -------------------------------------------------------------------------
    -- Concurrent address decode and bus sampling
    -- These run whenever A or IO changes. They are simulation-only
    -- conveniences; no clock or timing is involved.
    -------------------------------------------------------------------------
    addr    <= addr_index(A);   -- integer index, 0 if A is undefined
    addr_ok <= is_known(A);     -- TRUE when A has no undefined bits
    data_in <= IO;              -- write data as seen on the bus

    -------------------------------------------------------------------------
    -- Write process  (write_proc)
    --
    -- Purpose : store the bus value into the addressed word while a write
    --           cycle is active.
    -- Active  : CSn = '0' AND WEn = '0' (datasheet truth table, write row).
    -- Level-sensitive: while active, every change of IO or A
    --           re-writes the addressed word. The value left in ram is the
    --           bus value at the moment WEn or CSn returns high.
    -- Undefined address: an error is reported and the write is suppressed,
    --           so ram is never written at index 0 by mistake.
    --
    -- The process reads A directly, NOT the derived signals addr and addr_ok.
    -- addr and addr_ok are updated one delta cycle after A. If this process
    -- used them, a testbench that changes A and the strobes in the same delta
    -- could write to the old address (a simulation race, found in testing).
    --
    -- Sensitivity list: CSn, WEn, IO, A.
    -------------------------------------------------------------------------
    write_proc : process(CSn, WEn, IO, A)
    begin
        if CSn = '0' and WEn = '0' then
            -- Report the undefined-address case as a simulation error.
            assert is_known(A)
                report "HM6116: write cycle with undefined address (A contains U/X/Z/W/-); write suppressed"
                severity error;

            -- Only write when the address is fully defined.
            if is_known(A) then
                ram(addr_index(A)) <= IO;
            end if;
        end if;
    end process write_proc;

    -------------------------------------------------------------------------
    -- Address guard  (addr_guard)
    --
    -- Purpose : report a violation of the datasheet requirement that the
    --           address stays valid until the end of the write (tAW, write
    --           cycle notes p.67-68).
    -- Trigger : any change of A.
    -- Action  : if a write is active at that moment, report an error.
    --
    -- Notes   :
    --   * This process does NOT prevent the write. The level-sensitive
    --     write_proc will write into the new address. The error tells the
    --     user that the testbench or system model changed the address during
    --     a write, which on the real device would corrupt the memory.
    --   * "Address changed" is detected by the event on A itself. An address
    --     change in the same delta cycle as WEn falling is a race; the guard
    --     may or may not see the write as active. Keep A stable before WEn
    --     falls, as the datasheet requires.
    --   * Only the event on A is seen. A change of the decoded value without
    --     an event on A is not possible in this model.
    -------------------------------------------------------------------------
    addr_guard : process(A)
    begin
        if CSn = '0' and WEn = '0' then
            assert false
                report "HM6116: address changed during write cycle (tAW violation); level-sensitive write may land on the wrong location"
                severity error;
        end if;
    end process addr_guard;

    -------------------------------------------------------------------------
    -- Read path  (data_out)
    --
    -- Purpose : present the contents of the addressed word.
    -- Defined address : data_out = ram(addr).
    -- Undefined address: data_out = 'X' on all bits. This is a simulation
    --           value that makes the problem visible on the bus, rather than
    --           silently returning the contents of word 0.
    --
    -- This is a concurrent assignment, so it updates whenever ram, addr or
    -- addr_ok changes. data_out is driven onto IO only by the tri-state
    -- control below.
    -------------------------------------------------------------------------
    data_out <= ram(addr) when addr_ok else (others => 'X');

    -------------------------------------------------------------------------
    -- Tri-state control  (bus driver)
    --
    -- Purpose : decide whether the memory drives the IO bus.
    -- Drive   : CSn = '0' AND WEn = '1' AND OEn = '0'
    --           (chip selected, read cycle, output enabled).
    -- Release : otherwise, IO is set to 'Z' so an external driver (the
    --           testbench during a write) can own the bus without contention.
    --
    -- Note on contention: during a write, IO must be driven by the external
    -- source only. If both the model and an external driver drive IO, the
    -- simulator resolves the value to 'X'. That is a testbench error and is
    -- not detected by this model.
    -------------------------------------------------------------------------
    IO <= data_out when (CSn = '0' and WEn = '1' and OEn = '0')
          else (others => 'Z');

end architecture rtl;
