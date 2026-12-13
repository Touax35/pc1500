-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- File       : vcCPUBus.vhd
-- Description: Virtual CPU Bus model for OSVVM testbench
-- Author     : LioneL@Tchernatins.ky
-- Date       : 
-------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library osvvm;
context osvvm.OsvvmContext; -- Alerts and logs

library osvvm_common;
context osvvm_common.OsvvmCommonContext; -- StreamRecType and MIT

entity vcCPUBus is
  generic (
    MODEL_ID_NAME   : string := "";
    BASE_ADDRESS    : std_logic_vector(16 downto 0) := (others => '0');
    DEFAULT_DELAY   : time   := 1 ns;
    tpd_Clk_Address : time   := 1 ns;
    tpd_Clk_Write   : time   := 1 ns;
    tpd_Clk_oData   : time   := 1 ns
  );
  port (
    clk         : in    std_logic;
    nReset      : in    std_logic;

    -- CPU Bus Signals
    CS0         : out   std_logic;                     -- Pin 26, active-high
    CS1         : out   std_logic;                     -- Pin 27, active-high
    nCS2        : out   std_logic;                     -- Pin 28, active-low (/CS2)
    RS          : out   std_logic_vector(3 downto 0);  -- Pins 29-32 (RS0-RS3)
    D           : inout std_logic_vector(7 downto 0);  -- Pins 52-59
    RW          : out   std_logic;                     -- Pin 33 ('1' = read, '0' = write)

    -- Memory Enable Inputs
    ME0         : out   std_logic;                     -- Pin 34
    ME1         : out   std_logic;                     -- Pin 35
    DME0        : in    std_logic;                     -- Pin 40
    DME1        : in    std_logic;                     -- Pin 41

    -- Wait Condition Inputs
    W0          : out   std_logic;                     -- Pin 36
    W1          : out   std_logic;                     -- Pin 37
    WAIT_OUT    : in    std_logic;                     -- Pin 42

    -- PΦ – Latch Clock for OPC Register
    P_PHI       : out   std_logic;                     -- Pin 17

    -- OSVVM Interface
    TransRec    : inout AddressBusRecType
  );

  constant MODEL_INSTANCE_NAME : string := 
    IfElse(MODEL_ID_NAME /= "", MODEL_ID_NAME, PathTail(to_lower(vcCPUBus'PATH_NAME)));
end entity vcCPUBus;

-------------------------------------------------------------------------------

architecture Behavioral of vcCPUBus is
  signal ModelID : AlertLogIDType;
begin

  -- Initialize Alert Log ID
  Initialize : process
  begin
    ModelID <= NewID(MODEL_INSTANCE_NAME);
    wait;
  end process Initialize;

  -- Transaction Handler Process
  TransactionHandler : process
    variable Operation : AddressBusOperationType;
    variable Address   : std_logic_vector(16 downto 0);
    -- OPT_HONOUR_WAIT (LH5810_TbPkg): when true, an access is held while
    -- WAIT is high, as the LH5801 does: WAIT is sampled on each ΦOS falling
    -- edge after the first rising edge, and each high sample adds one cycle.
    -- Off by default, so register accesses keep their fixed length.
    variable HonourWait : boolean := false;
    -- OPT_SELECT (LH5810_TbPkg): levels driven during an access, as bits
    -- 0 CS0, 1 CS1, 2 /CS2, 3 ME1 enable (ME1 = enable and not A16; ME0 = A16).
    -- Default 11: CS0 = CS1 = 1, /CS2 = 0, ME1 enabled (chip selected).
    variable SelBits    : std_logic_vector(3 downto 0) := "1011";

    procedure hold_while_wait is
    begin
      if HonourWait then
        loop
          WaitForClock(Clk, 1, '0');       -- falling edge: sample WAIT
          exit when WAIT_OUT /= '1';
          WaitForClock(Clk);               -- one more cycle
        end loop;
      end if;
    end procedure hold_while_wait;
    constant RS_MASK   : std_logic_vector(16 downto 0) := "00000000000001111";
  begin

    -- Initial signal states
    CS0      <= '0';
    CS1      <= '0';
    nCS2     <= '1';
    RS       <= (others => '0');
    D        <= (others => 'Z');
    RW       <= '1'; -- Read mode by default
    ME0      <= '0';
    ME1      <= '0';
    W0       <= '0';
    W1       <= '0';
    P_PHI    <= '0';

    loop
      WaitForTransaction(Clk, TransRec.Rdy, TransRec.Ack);
      Operation := TransRec.Operation;

      case Operation is

        when WRITE_OP =>
          Address := SafeResize(TransRec.Address, Address'length) and (BASE_ADDRESS or RS_MASK);

          -- Setup signals for write operation
          ME0   <= '0' after tpd_Clk_Address;
          ME1   <= '0' after tpd_Clk_Address;
          RW    <= '1' after tpd_Clk_Write;
          --WWAIT <= '0' after tpd_Clk_Write;
          D     <= (others => 'Z') after tpd_Clk_oData;

          WaitForClock(Clk, 1, '0'); -- Falling edge

          if SafeResize(TransRec.Address, RS'length) /= x"0" then
            -- Write to memory location
            ME1   <= SelBits(3) and not(Address(16)) after tpd_Clk_Address;
            ME0   <= Address(16) after tpd_Clk_Address;
            RS    <= SafeResize(Address, RS'length) after tpd_Clk_Address;
            CS0   <= SelBits(0) after tpd_Clk_Address;
            CS1   <= SelBits(1) after tpd_Clk_Address;
            nCS2  <= SelBits(2) after tpd_Clk_Address;

            WaitForClock(Clk); -- Rising edge

            RW    <= '0' after tpd_Clk_Write;
            D     <= SafeResize(TransRec.DataToModel, D'length) after tpd_Clk_oData;
  
            -- WAIT may be inserted here
            --WWAIT <= '0' after tpd_Clk_Write;
            --WaitForClock(Clk, 1, '0'); -- falling edge
            --WWAIT <= '1' after tpd_Clk_Write;
            hold_while_wait;

            WaitForClock(Clk); -- Next clock cycle
          else
            -- Special case: write to base address (e.g., opcode latch)
            WaitForClock(Clk); -- Rising edge

            D     <= SafeResize(TransRec.DataToModel, D'length) after tpd_Clk_oData;
            WaitForClock(Clk, 1, '0'); -- Falling edge

            P_PHI <= '1' after tpd_Clk_Write;
            WaitForClock(Clk);
            WaitForClock(Clk);
            P_PHI <= '0' after tpd_Clk_Write;
            WaitForClock(Clk); -- hold D through the PΦ falling edge
          end if;

          -- Reset signals after transaction
          ME0   <= '0' after tpd_Clk_Address;
          ME1   <= '0' after tpd_Clk_Address;
          CS0   <= '0' after tpd_Clk_Address;
          CS1   <= '0' after tpd_Clk_Address;
          nCS2  <= '1' after tpd_Clk_Address;
          --WWAIT <= '0' after tpd_Clk_Write;
          RW    <= '1' after tpd_Clk_Write;
          D     <= (others => 'Z') after tpd_Clk_oData;

          Log(ModelID, "Write: RS=" & to_hxstring(SafeResize(TransRec.Address, 16)) & 
              " D=" & to_hxstring(SafeResize(TransRec.DataToModel, 8)), INFO);

        when READ_OP | READ_CHECK =>
          Address := SafeResize(TransRec.Address, Address'length) and (BASE_ADDRESS or RS_MASK);

          -- Setup signals for read operation
          ME0   <= '0' after tpd_Clk_Address;
          ME1   <= '0' after tpd_Clk_Address;
          RW    <= '1' after tpd_Clk_Write;
          --WWAIT <= '0' after tpd_Clk_Write;
          D     <= (others => 'Z') after tpd_Clk_oData;

          WaitForClock(Clk, 1, '0'); -- Falling edge

          ME1   <= SelBits(3) and not(Address(16)) after tpd_Clk_Address;
          ME0   <= Address(16) after tpd_Clk_Address;
          RS    <= SafeResize(Address, RS'length) after tpd_Clk_Address;
          CS0   <= SelBits(0) after tpd_Clk_Address;
          CS1   <= SelBits(1) after tpd_Clk_Address;
          nCS2  <= SelBits(2) after tpd_Clk_Address;

          --WWAIT <= '0' after tpd_Clk_Write;
          WaitForClock(Clk); -- Rising edge
          --WWAIT <= '0' after tpd_Clk_Write;

          hold_while_wait;
          WaitForClock(Clk); -- Second rising edge to capture data

          TransRec.DataFromModel <= SafeResize(D, TransRec.DataFromModel'length);

          -- Reset signals
          ME0   <= '0' after tpd_Clk_Address;
          ME1   <= '0' after tpd_Clk_Address;
          CS0   <= '0' after tpd_Clk_Address;
          CS1   <= '0' after tpd_Clk_Address;
          nCS2  <= '1' after tpd_Clk_Address;
          --WWAIT <= '0' after tpd_Clk_Write;

          Log(ModelID, "Read: RS=" & to_hxstring(SafeResize(TransRec.Address, 16)) & 
              " D=" & to_hxstring(SafeResize(TransRec.DataToModel, 8)), INFO);

        when WAIT_FOR_CLOCK =>
          WaitForClock(Clk, TransRec.IntToModel);

        when SET_MODEL_OPTIONS =>
          if TransRec.Options = work.LH5810_TbPkg.OPT_HONOUR_WAIT then
            HonourWait := TransRec.BoolToModel;
          elsif TransRec.Options = work.LH5810_TbPkg.OPT_SELECT then
            SelBits := std_logic_vector(to_unsigned(TransRec.IntToModel, 4));
          else
            Alert(ModelID, "Unsupported model option: " & to_string(TransRec.Options), FAILURE);
          end if;

        when MULTIPLE_DRIVER_DETECT =>
          Alert(ModelID, "Multiple driver detected on TransRec", FAILURE);

        when others =>
          Alert(ModelID, "Unsupported operation: " & to_string(Operation), FAILURE);
      end case;
    end loop;

    wait;
  end process TransactionHandler;

end architecture Behavioral;