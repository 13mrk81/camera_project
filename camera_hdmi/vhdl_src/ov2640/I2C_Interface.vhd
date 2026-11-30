library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity I2C_Interface is
    generic (
        SID : std_logic_vector(7 downto 0) := x"42"
    );
    port (
        clk   : in    std_logic;
        siod  : inout std_logic;
        sioc  : out   std_logic;
        taken : out   std_logic;
        send  : in    std_logic;
        rega  : in    std_logic_vector(7 downto 0);
        value : in    std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of I2C_Interface is
    signal divider   : unsigned(7 downto 0) := "00000001";
    signal busy_sr   : std_logic_vector(31 downto 0) := (others => '0');
    signal data_sr   : std_logic_vector(31 downto 0) := (others => '1');
    signal sioc_temp : std_logic;
    signal taken_temp: std_logic;
    signal siod_temp : std_logic;
begin
    siod  <= siod_temp;
    sioc  <= sioc_temp;
    taken <= taken_temp;

    process(busy_sr, data_sr)
    begin
        if busy_sr(11 downto 10) = "10" or
           busy_sr(20 downto 19) = "10" or
           busy_sr(29 downto 28) = "10" then
            siod_temp <= 'Z';
        else
            siod_temp <= data_sr(31);
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            taken_temp <= '0';

            if busy_sr(31) = '0' then
                sioc_temp <= '1';

                if send = '1' then
                    if divider = x"00" then
                        data_sr <= "100" & SID & '0' & rega & '0' & value & '0' & "01";
                        busy_sr <= "111" & "111111111" & "111111111" & "111111111" & "11";
                        taken_temp <= '1';
                    else
                        divider <= divider + 1;
                    end if;
                end if;
            else
                case busy_sr(31 downto 29) & busy_sr(2 downto 0) is
                    when "111111" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '1';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '1';
                        end case;

                    when "111110" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '1';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '1';
                        end case;

                    when "111100" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '0';
                            when "01" => sioc_temp <= '0';
                            when "10" => sioc_temp <= '0';
                            when others => sioc_temp <= '0';
                        end case;

                    when "110000" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '0';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '1';
                        end case;

                    when "100000" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '1';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '1';
                        end case;

                    when "000000" =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '1';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '1';
                        end case;

                    when others =>
                        case divider(7 downto 6) is
                            when "00" => sioc_temp <= '0';
                            when "01" => sioc_temp <= '1';
                            when "10" => sioc_temp <= '1';
                            when others => sioc_temp <= '0';
                        end case;
                end case;

                if divider = x"FF" then
                    busy_sr <= busy_sr(30 downto 0) & '0';
                    data_sr <= data_sr(30 downto 0) & '1';
                    divider <= (others => '0');
                else
                    divider <= divider + 1;
                end if;
            end if;
        end if;
    end process;
end architecture;
