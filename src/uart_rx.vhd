-- Receive module for Basys3 music controller

-- Two input registers (rx_sync1 and rx_sync2) are used to prevent metastability

Library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity uart_rx is
    generic (
        CLK_FREQ  : integer := 100_000_000; -- 100MHZ Clock
        BAUD_RATE : integer := 9600 -- Target UART Baud rate
    );
    port (
        clk     : in std_logic;
        rx_in   : in std_logic;
        rst     : in std_logic;
        rx_data : out std_logic_vector(7 downto 0);
        rx_done : out std_logic
    );
end entity uart_rx;

architecture rtl of uart_rx is
    type T_STATE is
        (IDLE,START_BIT,DATA_BITS,STOP_BIT);
    signal STATE          : T_STATE := IDLE;
    signal rx_sync1       : std_logic := '1'; -- Sync signals for bit switch detection
    signal rx_sync2       : std_logic := '1';
    constant CLKS_PER_BIT : integer := CLK_FREQ/BAUD_RATE;
    constant HALF_BIT     : integer := CLKS_PER_BIT / 2;
    signal clk_cnt        : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_idx        : integer range 0 to 7 := 0;
    signal rx_shift       : std_logic_vector(7 downto 0) := (others => '0');
begin
    LOGIC : process(clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                clk_cnt <= 0;
                bit_idx <= 0;
                rx_done <= '0';
                rx_sync1 <= '1';
                rx_sync2 <= '1';
            else
                -- Syncronizer
                rx_sync1 <= rx_in;
                rx_sync2 <= rx_sync1;
                
                -- Pulses low
                rx_done <= '0';
                
                case state is
                    when IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        rx_done <= '0';
                        if rx_sync2 = '0' then
                            state <= START_BIT;
                        end if;
                    when START_BIT =>
                        if clk_cnt = HALF_BIT - 1 then
                            if rx_sync2 = '0' then
                                clk_cnt <= 0;
                                state <= DATA_BITS;
                            else
                                state <= IDLE; -- False positive
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                    when DATA_BITS =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            rx_shift(bit_idx) <= rx_sync2;
                            if bit_idx < 7 then
                                bit_idx <= bit_idx + 1;
                            else
                                state <= STOP_BIT;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                    when STOP_BIT =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            if rx_sync2 = '1' then  
                                rx_data <= rx_shift;
                                rx_done <= '1';
                            end if;
                            state <= IDLE;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;