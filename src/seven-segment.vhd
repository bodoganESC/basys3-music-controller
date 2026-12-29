-- Multiplexed 4-digit 7-segment display driver for the Basys 3 (active-low seg & an)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity seven_seg is
    port (
        clk : in  std_logic;                    -- 100 MHz system clock
        rst : in  std_logic;                    -- Active-high synchronous reset
        d3  : in  std_logic_vector(7 downto 0); -- Leftmost digit (ASCII)
        d2  : in  std_logic_vector(7 downto 0);
        d1  : in  std_logic_vector(7 downto 0);
        d0  : in  std_logic_vector(7 downto 0); -- Rightmost digit (ASCII)
        seg : out std_logic_vector(6 downto 0); -- Cathodes: (g, f, e, d, c, b, a), active-low
        an  : out std_logic_vector(3 downto 0)  -- Anodes: an(3)=leftmost, an(0)=rightmost, active-low
    );
end entity seven_seg;

architecture rtl of seven_seg is
    -- 18-bit counter @ 100 MHz -> top 2 bits toggle every ~2.62 ms (~95 Hz full refresh)
    signal refresh_cnt : unsigned(17 downto 0) := (others => '0');
    signal digit_sel   : std_logic_vector(1 downto 0);
    signal curr_char   : std_logic_vector(7 downto 0);
begin

    -- 1. Clock divider / refresh counter
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                refresh_cnt <= (others => '0');
            else
                refresh_cnt <= refresh_cnt + 1;
            end if;
        end if;
    end process;

    digit_sel <= std_logic_vector(refresh_cnt(17 downto 16));

    -- 2. Anode & character multiplexer (only one anode LOW at a time)
    with digit_sel select
        an <= "1110" when "00", -- Digit 0 (rightmost)
              "1101" when "01", -- Digit 1
              "1011" when "10", -- Digit 2
              "0111" when others; -- Digit 3 (leftmost)

    with digit_sel select
        curr_char <= d0 when "00",
                     d1 when "01",
                     d2 when "10",
                     d3 when others;

    -- 3. ASCII-to-7-segment decoder (active-low: '0' = segment ON, '1' = OFF)
    -- Bit order: "gfedcba" -> seg(6)=g ... seg(0)=a
    process(curr_char)
    begin
        case curr_char is
            -- Digits '0' to '9' (0x30 - 0x39)
            when x"30" => seg <= "1000000"; -- 0
            when x"31" => seg <= "1111001"; -- 1
            when x"32" => seg <= "0100100"; -- 2
            when x"33" => seg <= "0110000"; -- 3
            when x"34" => seg <= "0011001"; -- 4
            when x"35" => seg <= "0010010"; -- 5
            when x"36" => seg <= "0000010"; -- 6
            when x"37" => seg <= "1111000"; -- 7
            when x"38" => seg <= "0000000"; -- 8
            when x"39" => seg <= "0010000"; -- 9

            -- Punctuation & symbols
            when x"2D" => seg <= "0111111"; -- '-'
            when x"20" => seg <= "1111111"; -- ' ' (space / blank)

            -- Common letters (handles uppercase and lowercase identically)
            when x"41" | x"61" => seg <= "0001000"; -- A
            when x"42" | x"62" => seg <= "0000011"; -- b
            when x"43" | x"63" => seg <= "1000110"; -- C
            when x"44" | x"64" => seg <= "0100001"; -- d
            when x"45" | x"65" => seg <= "0000110"; -- E
            when x"46" | x"66" => seg <= "0001110"; -- F
            when x"47" | x"67" => seg <= "0100010"; -- G (sort of)
            when x"48" | x"68" => seg <= "0001001"; -- H
            when x"49" | x"69" => seg <= "1111001"; -- I
            when x"4A" | x"6A" => seg <= "1100001"; -- J
            when x"4C" | x"6C" => seg <= "1000111"; -- L
            when x"4E" | x"6E" => seg <= "0101011"; -- n
            when x"4F" | x"6F" => seg <= "1000000"; -- O
            when x"50" | x"70" => seg <= "0001100"; -- P
            when x"52" | x"72" => seg <= "0101111"; -- r
            when x"53" | x"73" => seg <= "0010010"; -- S
            when x"54" | x"74" => seg <= "0000111"; -- t
            when x"55" | x"75" => seg <= "1000001"; -- U
            when x"59" | x"79" => seg <= "0010001"; -- y

            when others => seg <= "1111111"; -- Blank for unsupported characters
        end case;
    end process;

end architecture rtl;