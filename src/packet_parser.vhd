-- Packet parser for 6-byte UART frames: [HEADER, D3, D2, D1, D0, VOL]
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity packet_parser is
    generic (
        HEADER_BYTE : std_logic_vector(7 downto 0) := x"24" -- Start-of-packet marker
    );
    port (
        clk       : in  std_logic;                    -- 100 MHz system clock
        rst       : in  std_logic;                    -- Active-high synchronous reset
        rx_data   : in  std_logic_vector(7 downto 0); -- Incoming byte from uart_rx
        rx_done   : in  std_logic;                    -- 1-clock pulse when rx_data is valid
        d3        : out std_logic_vector(7 downto 0); -- Leftmost 7-seg digit/char
        d2        : out std_logic_vector(7 downto 0);
        d1        : out std_logic_vector(7 downto 0);
        d0        : out std_logic_vector(7 downto 0); -- Rightmost 7-seg digit/char
        vol       : out std_logic_vector(7 downto 0); -- Volume / visualizer byte
        pkt_valid : out std_logic                     -- 1-clock pulse on completed packet
    );
end entity packet_parser;

architecture rtl of packet_parser is
    type T_STATE is (WAIT_HEADER, READ_PAYLOAD);
    signal state    : T_STATE := WAIT_HEADER;
    signal byte_idx : integer range 0 to 4 := 0;

    -- Buffer registers prevent partial updates on the 7-seg display mid-packet
    signal d3_buf, d2_buf, d1_buf, d0_buf : std_logic_vector(7 downto 0) := (others => '0');

    -- Live output registers
    signal d3_reg, d2_reg, d1_reg, d0_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal vol_reg                        : std_logic_vector(7 downto 0) := (others => '0');
begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state     <= WAIT_HEADER;
                byte_idx  <= 0;
                d3_buf    <= (others => '0');
                d2_buf    <= (others => '0');
                d1_buf    <= (others => '0');
                d0_buf    <= (others => '0');
                d3_reg    <= (others => '0');
                d2_reg    <= (others => '0');
                d1_reg    <= (others => '0');
                d0_reg    <= (others => '0');
                vol_reg   <= (others => '0');
                pkt_valid <= '0';
            else
                pkt_valid <= '0'; -- Default pulse low every cycle

                if rx_done = '1' then
                    case state is
                        when WAIT_HEADER =>
                            if rx_data = HEADER_BYTE then
                                byte_idx <= 0;
                                state    <= READ_PAYLOAD;
                            end if;

                        when READ_PAYLOAD =>
                            case byte_idx is
                                when 0 =>
                                    d3_buf   <= rx_data;
                                    byte_idx <= 1;
                                when 1 =>
                                    d2_buf   <= rx_data;
                                    byte_idx <= 2;
                                when 2 =>
                                    d1_buf   <= rx_data;
                                    byte_idx <= 3;
                                when 3 =>
                                    d0_buf   <= rx_data;
                                    byte_idx <= 4;
                                when 4 =>
                                    -- Commit all 5 payload bytes simultaneously
                                    d3_reg    <= d3_buf;
                                    d2_reg    <= d2_buf;
                                    d1_reg    <= d1_buf;
                                    d0_reg    <= d0_buf;
                                    vol_reg   <= rx_data;
                                    pkt_valid <= '1';
                                    byte_idx  <= 0;
                                    state     <= WAIT_HEADER;
                            end case;
                    end case;
                end if;
            end if;
        end if;
    end process;

    d3  <= d3_reg;
    d2  <= d2_reg;
    d1  <= d1_reg;
    d0  <= d0_reg;
    vol <= vol_reg;

end architecture rtl;