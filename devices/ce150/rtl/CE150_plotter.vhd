-- SPDX-License-Identifier: GPL-3.0-or-later
-- Mechanical model of the CE-150 plotter, from the port C of its LH5811 (OPC).
--
--   PC0-PC3  motor A (carriage, X). PC4-PC7  motor B (paper and pen, Y).
--   Each motor is a 4-phase stepper with two phases on: 0011, 1001, 1100, 0110, 0011 ...
--   The ROM turns the ring to the right to count its position up (A316H, A33CH). One valid
--   move of the ring is one step: right is +1, left is -1. Any other change (all off, a jump
--   of two) is no step. The last phase that was on is kept, so a motor that is switched off
--   and on again at the same phase makes no step.
--
--   Pen revolver. The four pens sit on a ratchet. The ROM never reads the color back: the routine at
--   A629H moves the carriage to the stop and makes two round trips of 30 steps from it, then adds 1 to
--   its own color byte (79F3H). The model counts a round trip as one half step of the revolver when it
--   leaves the home zone, peaks between WIGGLE_MIN and WIGGLE_MAX steps and comes back. Longer trips
--   (printing, the run to the stop) do not count. The first such trip after a reset is the homing
--   wiggle of the startup (A66FH): it does not count. COLOR = half steps / 2, modulo 4. This is
--   inferred from the ROM and a GHDL run, see doc/CE150_connections.md.
--
--   Position of motor A: 0 at the left stop, it cannot go below it. Position of motor B is
--   not limited.
--   HOME (PB2 of the LH5811) is 1 while motor A is in the home zone, X < HOME_ZONE.
--   The ROM homes at A66FH: it steps +30 and -30, switches the motors off, and reads PB2
--   three times. It stops when it reads 1 at least two times. (The listing of lhdump names the
--   branches 89 and 8B the wrong way round: the run of the battery test shows it.) This is inferred from the ROM, see
--   doc/CE150_connections.md. The sensor and the stop are not on a schematic that we have.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity CE150_plotter is
    generic (HOME_ZONE : natural := 4;
             WIGGLE_MIN : natural := 25;
             WIGGLE_MAX : natural := 35);
    port (
        clk    : in  std_logic;
        RESET  : in  std_logic;
        PC     : in  std_logic_vector(7 downto 0);
        HOME   : out std_logic;
        COLOR  : out std_logic_vector(1 downto 0);       -- pen of the revolver
        X_POS  : out signed(15 downto 0);
        Y_POS  : out signed(15 downto 0);
        X_STEP : out std_logic;                     -- one clk pulse for each step
        X_DIR  : out std_logic;                     -- '1' = +1
        Y_STEP : out std_logic;
        Y_DIR  : out std_logic
    );
end entity;

architecture rtl of CE150_plotter is
    -- ring index of a nibble, 4 = not a ring state
    function ring (n : std_logic_vector(3 downto 0)) return natural is
    begin
        case n is
            when "0011" => return 0;
            when "1001" => return 1;
            when "1100" => return 2;
            when "0110" => return 3;
            when others => return 4;
        end case;
    end function;

    signal ax, by       : signed(15 downto 0) := (others => '0');
    signal la, lb       : natural range 0 to 3 := 0;
    signal known_a, known_b : std_logic := '0';
    signal pc_q         : std_logic_vector(7 downto 0) := (others => '0');
    signal outside      : std_logic := '0';
    signal peak         : signed(15 downto 0) := (others => '0');
    signal half         : unsigned(2 downto 0) := (others => '0');
    signal seen_first   : std_logic := '0';
begin
    COLOR <= std_logic_vector(half(2 downto 1));
    X_POS <= ax;
    Y_POS <= by;
    HOME   <= '1' when ax < to_signed(HOME_ZONE, 16) else '0';

    process (clk)
        variable ia, ib : natural range 0 to 4;
    begin
        if rising_edge(clk) then
            X_STEP <= '0'; Y_STEP <= '0';
            pc_q <= PC;
            if RESET = '1' then
                ax <= (others => '0'); by <= (others => '0');
                known_a <= '0'; known_b <= '0';
                outside <= '0'; peak <= (others => '0'); half <= (others => '0'); seen_first <= '0';
            else
                -- revolver: one round trip out of the home zone
                if ax < to_signed(HOME_ZONE, 16) then
                    if outside = '1' then
                        outside <= '0';
                        if peak >= to_signed(WIGGLE_MIN, 16) and peak <= to_signed(WIGGLE_MAX, 16) then
                            if seen_first = '0' then seen_first <= '1'; else half <= half + 1; end if;
                        end if;
                    end if;
                    peak <= (others => '0');
                else
                    outside <= '1';
                    if ax > peak then peak <= ax; end if;
                end if;
                if PC(3 downto 0) /= pc_q(3 downto 0) then
                    ia := ring(PC(3 downto 0));
                    if ia < 4 then
                        if known_a = '1' then
                            if ia = (la + 1) mod 4 then
                                ax <= ax + 1; X_STEP <= '1'; X_DIR <= '1';
                            elsif (ia + 1) mod 4 = la and ax > 0 then
                                ax <= ax - 1; X_STEP <= '1'; X_DIR <= '0';
                            end if;
                        end if;
                        la <= ia; known_a <= '1';
                    end if;
                end if;
                if PC(7 downto 4) /= pc_q(7 downto 4) then
                    ib := ring(PC(7 downto 4));
                    if ib < 4 then
                        if known_b = '1' then
                            if ib = (lb + 1) mod 4 then
                                by <= by + 1; Y_STEP <= '1'; Y_DIR <= '1';
                            elsif (ib + 1) mod 4 = lb then
                                by <= by - 1; Y_STEP <= '1'; Y_DIR <= '0';
                            end if;
                        end if;
                        lb <= ib; known_b <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture;
