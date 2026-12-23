----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 12/23/2026 04:29:01 PM
-- Design Name: 
-- Module Name: uart_rx_tb - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity uart_rx_tb is
    -- Testbenches have no ports
end entity uart_rx_tb;

architecture sim of uart_rx_tb is
    -- Clock & baud parameters
    constant CLK_FREQ  : integer := 100_000_000; -- 100 MHz Basys 3 clock
    constant BAUD_RATE : integer := 9600;        -- Change to e.g. 10_000_000 for ultra-fast sim

    constant CLK_PERIOD : time := 10 ns;         -- 1 / 100 MHz
    constant BIT_PERIOD : time := 1 sec / BAUD_RATE; -- ~104.167 us at 9600 baud

    -- Signals connected to the Unit Under Test (UUT)
    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal rx_in   : std_logic := '1'; -- UART idle line is HIGH
    signal rx_data : std_logic_vector(7 downto 0);
    signal rx_done : std_logic;

begin
    -- 1. Instantiate the Unit Under Test (UUT)
    uut : entity work.uart_rx
        generic map (
            CLK_FREQ  => CLK_FREQ,
            BAUD_RATE => BAUD_RATE
        )
        port map (
            clk     => clk,
            rx_in   => rx_in,
            rst     => rst,
            rx_data => rx_data,
            rx_done => rx_done
        );

    -- 2. Generate 100 MHz system clock
    clk <= not clk after CLK_PERIOD / 2;

    -- 3. Stimulus & self-checking process
    stim_proc : process
        -- Helper procedure to transmit one UART byte (LSB first)
        procedure send_byte(
            constant byte_to_send : in std_logic_vector(7 downto 0)
        ) is
        begin
            -- Start bit ('0')
            rx_in <= '0';
            wait for BIT_PERIOD;

            -- 8 Data bits (LSB first: bit 0 to bit 7)
            for i in 0 to 7 loop
                rx_in <= byte_to_send(i);
                wait for BIT_PERIOD;
            end loop;

            -- Stop bit ('1')
            rx_in <= '1';
            wait for BIT_PERIOD;
        end procedure send_byte;

        -- Helper procedure to check a received byte against expected value
        procedure test_byte(
            constant expected : in std_logic_vector(7 downto 0)
        ) is
        begin
            send_byte(expected);
            wait for CLK_PERIOD * 5; -- Small idle gap

            assert rx_data = expected
                report "MISMATCH! Expected 0x" & to_hstring(expected) &
                       ", got 0x" & to_hstring(rx_data)
                severity error;
        end procedure test_byte;

    begin
        -- Hold reset for 5 clock cycles
        rst   <= '1';
        rx_in <= '1';
        wait for CLK_PERIOD * 5;
        rst   <= '0';
        wait for CLK_PERIOD * 10;

        report "Starting UART RX simulation at " & integer'image(BAUD_RATE) & " baud...";

        -- Test 1: Standard ASCII 'A' (0x41 = 01000001)
        test_byte(x"41");
        report "Test 1 (0x41 / 'A') done.";

        -- Test 2: All zeros (0x00) - checks no reliance on mid-byte edges
        test_byte(x"00");
        report "Test 2 (0x00) done.";

        -- Test 3: All ones (0xFF)
        test_byte(x"FF");
        report "Test 3 (0xFF) done.";

        -- Test 4: Alternating bits (0x55 = 01010101)
        test_byte(x"55");
        report "Test 4 (0x55) done.";

        -- Test 5: False start-bit glitch (too short, should be ignored)
        rx_in <= '0';
        wait for BIT_PERIOD / 4; -- Drops low for only 25% of a bit
        rx_in <= '1';
        wait for BIT_PERIOD * 2;
        assert rx_done = '0'
            report "FAIL: Glitch falsely triggered rx_done!"
            severity error;
        report "Test 5 (Glitch rejection) done.";

        -- Test 6: Valid byte immediately after glitch (0xA5)
        test_byte(x"A5");
        report "Test 6 (0xA5 after glitch) done.";

        report "ALL TESTS COMPLETED." severity note;
        wait; -- Stop stimulus forever
    end process stim_proc;

end architecture sim;