----------------------------------------------------------------------------------
-- Company: 
-- Engineer: bodogan
-- 
-- Create Date: 12/28/2026 12:37:16 AM
-- Design Name: 
-- Module Name: top - rtl
-- Project Name: basys3-music-controller
-- Target Devices: Digilent Basys3
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments: Even though it is a uni project, variable names and
--                      comments are written in english because the project is on
--                      github, so if anybody needs the code they should be able
--                      to understand without needing to translate to their
--                      native language. If you are reading this, hi!
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity top is
    port ( 
           clk  : in STD_LOGIC;                     -- 100 MHz system clock (W5)
           btnC : in STD_LOGIC;                     -- Center button, active-high reset (U18)
           RsRx : in STD_LOGIC;                     -- USB-UART receive pin (B18)
           led  : out STD_LOGIC_VECTOR (7 downto 0) -- Output LEDs [7:0]
    );
end top;

architecture rtl of top is
    -- Internal wires connecting uart_rx to the LED register
    signal rx_data_s : STD_LOGIC_VECTOR (7 downto 0) := (others => '0');
    signal rx_done_s : STD_LOGIC;
    signal led_reg   : STD_LOGIC_VECTOR (7 downto 0) := (others => '0');
begin
    u_uart_rx : entity work.uart_rx
        generic map (
            CLK_FREQ => 100_000_000, -- 100MHz Clock
            BAUD_RATE => 9600
        )
        port map (
            clk     => clk,
            rx_in   => RsRx,
            rst     => btnC,
            rx_data => rx_data_s,
            rx_done => rx_done_s
        );
     
    process(clk)
    begin
        if rising_edge(clk) then
            if btnC = '1' then
                led_reg <= (others => '0');
            elsif rx_done_s = '1' then
                led_reg <= rx_data_s;
            end if;
        end if;
    end process;
    
    led <= led_reg;
    
end architecture rtl;
