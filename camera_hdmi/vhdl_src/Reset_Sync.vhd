library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Reset_Sync is
    port (
        clk       : in  std_logic;
        ext_reset : in  std_logic;
        resetn    : out std_logic
    );
end entity;

architecture rtl of Reset_Sync is
    signal reset_cnt : unsigned(3 downto 0) := (others => '0');
begin
    resetn <= '1' when reset_cnt = "1111" else '0';

    process(clk, ext_reset)
    begin
        if ext_reset = '0' then
            reset_cnt <= (others => '0');
        elsif rising_edge(clk) then
            if reset_cnt /= "1111" then
                reset_cnt <= reset_cnt + 1;
            else
                reset_cnt <= reset_cnt;
            end if;
        end if;
    end process;
end architecture;
