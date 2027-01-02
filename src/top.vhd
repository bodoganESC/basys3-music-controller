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

-- Top-level module for the Basys 3 Music Controller
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity top is
    port (
        clk  : in  std_logic;                     -- 100 MHz system clock (W5)
        sw0  : in  std_logic;                     -- Switch 0: active-high reset (V17)
        btnC : in  std_logic;                     -- Center button: Pause/Play
        btnU : in  std_logic;                     -- Up: Volume Up ('+')
        btnD : in  std_logic;                     -- Down: Volume Down ('-')
        btnL : in  std_logic;                     -- Left: Previous track ('B')
        btnR : in  std_logic;                     -- Right: Next ('N')
        RsRx : in  std_logic;                     -- USB-UART receive from PC (B18)
        RsTx : out std_logic;                     -- USB-UART transmit to PC (A18)
        seg  : out std_logic_vector(6 downto 0);  -- 7-segment cathodes (active-low)
        an   : out std_logic_vector(3 downto 0);  -- 7-segment anodes (active-low)
        led  : out std_logic_vector(15 downto 0)  -- 16-LED volume bar graph
    );
end entity top;

architecture rtl of top is
    -- UART RX <-> packet_parser
    signal rx_data_s : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_done_s : std_logic := '0';

    -- packet_parser <-> seven_seg / LEDs
    signal d3_s, d2_s, d1_s, d0_s : std_logic_vector(7 downto 0) := (others => '0');
    signal vol_s                  : std_logic_vector(7 downto 0) := (others => '0');
    signal pkt_valid_s            : std_logic := '0';

    -- Button handler <-> UART TX
    signal tx_data_s  : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_start_s : std_logic := '0';
    signal tx_busy_s  : std_logic := '0';
    signal tx_done_s  : std_logic := '0';

    -- Debounce & edge-detection registers (order: btnC, btnU, btnD, btnL, btnR)
    constant DEBOUNCE_MAX : integer := 1_000_000; -- ~10 ms at 100 MHz
    signal db_cnt         : integer range 0 to DEBOUNCE_MAX - 1 := 0;
    signal btn_sync       : std_logic_vector(4 downto 0) := (others => '0');
    signal btn_debounced  : std_logic_vector(4 downto 0) := (others => '0');
    signal btn_prev       : std_logic_vector(4 downto 0) := (others => '0');
begin

    -- 1. UART Receiver (9600 baud, 8N1)
    u_uart_rx : entity work.uart_rx
        generic map (
            CLK_FREQ  => 100_000_000,
            BAUD_RATE => 9600
        )
        port map (
            clk     => clk,
            rst     => sw0,
            rx_in   => RsRx,
            rx_data => rx_data_s,
            rx_done => rx_done_s
        );

    -- 2. 6-Byte Packet Parser: [0x24, D3, D2, D1, D0, VOL]
    u_packet_parser : entity work.packet_parser
        generic map (
            HEADER_BYTE => x"24"
        )
        port map (
            clk       => clk,
            rst       => sw0,
            rx_data   => rx_data_s,
            rx_done   => rx_done_s,
            d3        => d3_s,
            d2        => d2_s,
            d1        => d1_s,
            d0        => d0_s,
            vol       => vol_s,
            pkt_valid => pkt_valid_s
        );

    -- 3. Multiplexed 7-Segment Display Driver
    u_seven_seg : entity work.seven_seg
        port map (
            clk => clk,
            rst => sw0,
            d3  => d3_s,
            d2  => d2_s,
            d1  => d1_s,
            d0  => d0_s,
            seg => seg,
            an  => an
        );

    -- 4. UART Transmitter (9600 baud, 8N1)
    u_uart_tx : entity work.uart_tx
        generic map (
            CLK_FREQ  => 100_000_000,
            BAUD_RATE => 9600
        )
        port map (
            clk      => clk,
            rst      => sw0,
            tx_start => tx_start_s,
            tx_data  => tx_data_s,
            tx_out   => RsTx,
            tx_done  => tx_done_s,
            tx_busy  => tx_busy_s
        );

    -- 5. Volume Bar-Graph Mapper (assumes vol_s is 0..100)
    process(vol_s)
        variable vol_int : integer range 0 to 255;
    begin
        vol_int := to_integer(unsigned(vol_s));
        for i in 0 to 15 loop
            -- Lights LED i when vol >= (i+1)*6 (0 -> all off, 96..100 -> all 16 on)
            if vol_int >= (i + 1) * 6 then
                led(i) <= '1';
            else
                led(i) <= '0';
            end if;
        end loop;
    end process;

    -- 6. Button Debouncer & Single-Pulse TX Trigger
    process(clk)
        variable rising : std_logic_vector(4 downto 0);
    begin
        if rising_edge(clk) then
            if sw0 = '1' then
                db_cnt        <= 0;
                btn_sync      <= (others => '0');
                btn_debounced <= (others => '0');
                btn_prev      <= (others => '0');
                tx_start_s    <= '0';
                tx_data_s     <= (others => '0');
            else
                tx_start_s <= '0'; -- Default pulse low every cycle

                -- Sample raw buttons into synchronizer
                btn_sync <= btnC & btnU & btnD & btnL & btnR;

                -- Update debounced snapshot every ~10 ms
                if db_cnt = DEBOUNCE_MAX - 1 then
                    db_cnt        <= 0;
                    btn_debounced <= btn_sync;
                else
                    db_cnt <= db_cnt + 1;
                end if;

                -- Detect rising edges on the debounced buttons
                rising   := btn_debounced and (not btn_prev);
                btn_prev <= btn_debounced;

                -- Send one command byte per press if UART TX is idle
                if tx_busy_s = '0' then
                    if rising(4) = '1' then       -- btnC: Play/Pause ('P')
                        tx_data_s  <= x"50";
                        tx_start_s <= '1';
                    elsif rising(3) = '1' then    -- btnU: Volume Up ('+')
                        tx_data_s  <= x"2B";
                        tx_start_s <= '1';
                    elsif rising(2) = '1' then    -- btnD: Volume Down ('-')
                        tx_data_s  <= x"2D";
                        tx_start_s <= '1';
                    elsif rising(1) = '1' then    -- btnL: Previous Track ('B')
                        tx_data_s  <= x"42";
                        tx_start_s <= '1';
                    elsif rising(0) = '1' then    -- btnR: Next Track ('N')
                        tx_data_s  <= x"4E";
                        tx_start_s <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture rtl;