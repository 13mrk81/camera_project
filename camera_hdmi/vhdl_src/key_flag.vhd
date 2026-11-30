library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity key_flag is
    generic (
        clk_frequency : positive := 27000000;
        io_num        : positive := 1
    );
    port (
        clk      : in  std_logic;
        rst_n    : in  std_logic;
        key      : in  std_logic;
        key_flag : out std_logic
    );
end entity;

architecture rtl of key_flag is
    function clog2(n : positive) return natural is
        variable v : natural := n - 1;
        variable r : natural := 0;
    begin
        while v > 0 loop
            v := v / 2;
            r := r + 1;
        end loop;
        return r;
    end function;

    constant count_ms   : positive := clk_frequency / 1000;
    constant count_20ms : positive := count_ms * 20 - 1;
    constant count_500ms: positive := count_ms * 500 - 1;

    signal count_20ms_reg  : unsigned(clog2(count_20ms) + 9 downto 0);
    signal count_500ms_reg : unsigned(clog2(count_500ms) - 1 downto 0);
    signal key_input       : std_logic := '1';
    signal key_flag_reg    : std_logic;
begin
    key_flag <= key_flag_reg;

    process(clk)
    begin
        if rising_edge(clk) then
            key_input <= not key;
        end if;
    end process;

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            count_20ms_reg <= (others => '0');
        elsif rising_edge(clk) then
            if key_input = '1' then
                count_20ms_reg <= count_20ms_reg + 1;
            elsif count_20ms_reg >= to_unsigned(count_20ms, count_20ms_reg'length) then
                key_flag_reg <= not key_flag_reg;
                count_20ms_reg <= (others => '0');
            else
                count_20ms_reg <= (others => '0');
            end if;
        end if;
    end process;
end architecture;
