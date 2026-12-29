library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity uart_tx is
    generic (
        CLK_FREQ  : integer := 100_000_000; -- 100MHZ Clock
        BAUD_RATE : integer := 9600 -- Target UART Baud rate
    );
    port (
        clk      : in std_logic;
        rst      : in std_logic;
        tx_start : in std_logic;
        tx_data  : in std_logic_vector(7 downto 0);
        tx_out   : out std_logic; -- Wire to RsTx
        tx_done  : out std_logic;
        tx_busy  : out std_logic
    );
end uart_tx;

architecture rtl of uart_tx is
    type T_STATE is
        (IDLE,START_BIT,DATA_BITS,STOP_BIT);
    signal STATE          : T_STATE := IDLE;
    constant CLKS_PER_BIT : integer := CLK_FREQ/BAUD_RATE;
    signal clk_cnt        : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_idx        : integer range 0 to 7 := 0;
    signal tx_shift       : std_logic_vector(7 downto 0) := (others => '0');
begin
    LOGIC : process(clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                clk_cnt <= 0;
                bit_idx <= 0;
                tx_done <= '0';
                tx_busy <= '0';
                tx_out <= '1';
            else
                tx_done <= '0';
                
                case state is
                    when IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        tx_out  <= '1';
                        tx_busy <= '0';
                        if tx_start = '1' then
                            tx_shift <= tx_data;
                            tx_busy  <= '1';
                            state    <= START_BIT;
                        end if;
                    when START_BIT =>
                        tx_out <= '0';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            state   <= DATA_BITS;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                    when DATA_BITS =>
                        tx_out <= tx_shift(bit_idx);
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            if bit_idx < 7 then
                                bit_idx <= bit_idx + 1;
                            else
                                bit_idx <= 0;
                                state   <= STOP_BIT;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                    when STOP_BIT =>
                        tx_out <= '1';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            tx_busy <= '0';
                            tx_done <= '1';
                            state   <= IDLE;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end rtl;
