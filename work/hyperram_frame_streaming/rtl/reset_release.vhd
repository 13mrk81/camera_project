library ieee;
use ieee.std_logic_1164.all;

-- Assert immediately if a prerequisite is lost. Release on local clocks.
entity reset_release is
    port (clk, allow_i : in std_logic; rst_n_o : out std_logic);
end entity;

architecture rtl of reset_release is
    signal stages : std_logic_vector(1 downto 0) := (others => '0');
    attribute async_reg : string;
    attribute async_reg of stages : signal is "true";
begin
    process(clk, allow_i)
    begin
        if allow_i = '0' then
            stages <= (others => '0');
        elsif rising_edge(clk) then
            stages <= stages(0) & '1';
        end if;
    end process;
    rst_n_o <= stages(1);
end architecture;
