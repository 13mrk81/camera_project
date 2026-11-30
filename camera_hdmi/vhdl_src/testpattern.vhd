library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity testpattern is
    port (
        I_pxl_clk  : in  std_logic;
        I_rst_n    : in  std_logic;
        I_mode     : in  std_logic_vector(2 downto 0);
        I_single_r : in  std_logic_vector(7 downto 0);
        I_single_g : in  std_logic_vector(7 downto 0);
        I_single_b : in  std_logic_vector(7 downto 0);
        I_h_total  : in  std_logic_vector(11 downto 0);
        I_h_sync   : in  std_logic_vector(11 downto 0);
        I_h_bporch : in  std_logic_vector(11 downto 0);
        I_h_res    : in  std_logic_vector(11 downto 0);
        I_v_total  : in  std_logic_vector(11 downto 0);
        I_v_sync   : in  std_logic_vector(11 downto 0);
        I_v_bporch : in  std_logic_vector(11 downto 0);
        I_v_res    : in  std_logic_vector(11 downto 0);
        I_hs_pol   : in  std_logic;
        I_vs_pol   : in  std_logic;
        O_de       : out std_logic;
        O_hs       : out std_logic;
        O_vs       : out std_logic;
        O_data_r   : out std_logic_vector(7 downto 0);
        O_data_g   : out std_logic_vector(7 downto 0);
        O_data_b   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of testpattern is
    constant N : integer := 5;

    constant WHITE   : std_logic_vector(23 downto 0) := x"FFFFFF";
    constant YELLOW  : std_logic_vector(23 downto 0) := x"00FFFF";
    constant CYAN    : std_logic_vector(23 downto 0) := x"FFFF00";
    constant GREEN   : std_logic_vector(23 downto 0) := x"00FF00";
    constant MAGENTA : std_logic_vector(23 downto 0) := x"FF00FF";
    constant RED     : std_logic_vector(23 downto 0) := x"0000FF";
    constant BLUE    : std_logic_vector(23 downto 0) := x"FF0000";
    constant BLACK   : std_logic_vector(23 downto 0) := x"000000";

    signal V_cnt, H_cnt : unsigned(11 downto 0);
    signal Pout_de_w, Pout_hs_w, Pout_vs_w : std_logic;
    signal Pout_de_dn, Pout_hs_dn, Pout_vs_dn : std_logic_vector(N-1 downto 0);

    signal De_pos, De_neg, Vs_pos : std_logic;
    signal De_vcnt, De_hcnt, De_hcnt_d1, De_hcnt_d2 : unsigned(11 downto 0);

    signal Color_trig_num : unsigned(11 downto 0);
    signal Color_trig : std_logic;
    signal Color_cnt : unsigned(3 downto 0);
    signal Color_bar : std_logic_vector(23 downto 0);

    signal Net_h_trig, Net_v_trig : std_logic;
    signal Net_pos : std_logic_vector(1 downto 0);
    signal Net_grid : std_logic_vector(23 downto 0);

    signal Gray, Gray_d1 : std_logic_vector(23 downto 0);
    signal Single_color, Data_sel : std_logic_vector(23 downto 0);
    signal Data_tmp : std_logic_vector(23 downto 0);
begin
    Pout_de_w <= '1' when
        ((H_cnt >= (unsigned(I_h_sync) + unsigned(I_h_bporch))) and
         (H_cnt <= (unsigned(I_h_sync) + unsigned(I_h_bporch) + unsigned(I_h_res) - 1))) and
        ((V_cnt >= (unsigned(I_v_sync) + unsigned(I_v_bporch))) and
         (V_cnt <= (unsigned(I_v_sync) + unsigned(I_v_bporch) + unsigned(I_v_res) - 1)))
        else '0';

    Pout_hs_w <= not ('1' when
        ((H_cnt >= to_unsigned(0, 12)) and (H_cnt <= unsigned(I_h_sync) - 1))
        else '0');

    Pout_vs_w <= not ('1' when
        ((V_cnt >= to_unsigned(0, 12)) and (V_cnt <= unsigned(I_v_sync) - 1))
        else '0');

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            V_cnt <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if (V_cnt >= unsigned(I_v_total) - 1) and
               (H_cnt >= unsigned(I_h_total) - 1) then
                V_cnt <= (others => '0');
            elsif H_cnt >= unsigned(I_h_total) - 1 then
                V_cnt <= V_cnt + 1;
            else
                V_cnt <= V_cnt;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            H_cnt <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if H_cnt >= unsigned(I_h_total) - 1 then
                H_cnt <= (others => '0');
            else
                H_cnt <= H_cnt + 1;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Pout_de_dn <= (others => '0');
            Pout_hs_dn <= (others => '1');
            Pout_vs_dn <= (others => '1');
        elsif rising_edge(I_pxl_clk) then
            Pout_de_dn <= Pout_de_dn(N-2 downto 0) & Pout_de_w;
            Pout_hs_dn <= Pout_hs_dn(N-2 downto 0) & Pout_hs_w;
            Pout_vs_dn <= Pout_vs_dn(N-2 downto 0) & Pout_vs_w;
        end if;
    end process;

    O_de <= Pout_de_dn(4);

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            O_hs <= '1';
            O_vs <= '1';
        elsif rising_edge(I_pxl_clk) then
            if I_hs_pol = '1' then O_hs <= not Pout_hs_dn(3);
            else O_hs <= Pout_hs_dn(3); end if;

            if I_vs_pol = '1' then O_vs <= not Pout_vs_dn(3);
            else O_vs <= Pout_vs_dn(3); end if;
        end if;
    end process;

    De_pos <= '1' when Pout_de_dn(1) = '0' and Pout_de_dn(0) = '1' else '0';
    De_neg <= '1' when Pout_de_dn(1) = '1' and Pout_de_dn(0) = '0' else '0';
    Vs_pos <= '1' when Pout_vs_dn(1) = '0' and Pout_vs_dn(0) = '1' else '0';

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            De_hcnt <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if De_pos = '1' then
                De_hcnt <= (others => '0');
            elsif Pout_de_dn(1) = '1' then
                De_hcnt <= De_hcnt + 1;
            else
                De_hcnt <= De_hcnt;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            De_vcnt <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if Vs_pos = '1' then
                De_vcnt <= (others => '0');
            elsif De_neg = '1' then
                De_vcnt <= De_vcnt + 1;
            else
                De_vcnt <= De_vcnt;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Color_trig_num <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if Pout_de_dn(1) = '0' then
                Color_trig_num <= resize(unsigned(I_h_res(11 downto 3)), 12);
            elsif Color_trig = '1' and Pout_de_dn(1) = '1' then
                Color_trig_num <= Color_trig_num + resize(unsigned(I_h_res(11 downto 3)), 12);
            else
                Color_trig_num <= Color_trig_num;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Color_trig <= '0';
        elsif rising_edge(I_pxl_clk) then
            if De_hcnt = Color_trig_num - 1 then Color_trig <= '1';
            else Color_trig <= '0'; end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Color_cnt <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if Pout_de_dn(1) = '0' then
                Color_cnt <= (others => '0');
            elsif Color_trig = '1' and Pout_de_dn(1) = '1' then
                Color_cnt <= Color_cnt + 1;
            else
                Color_cnt <= Color_cnt;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Color_bar <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if Pout_de_dn(2) = '1' then
                case Color_cnt is
                    when "0000" => Color_bar <= WHITE;
                    when "0001" => Color_bar <= YELLOW;
                    when "0010" => Color_bar <= CYAN;
                    when "0011" => Color_bar <= GREEN;
                    when "0100" => Color_bar <= MAGENTA;
                    when "0101" => Color_bar <= RED;
                    when "0110" => Color_bar <= BLUE;
                    when "0111" => Color_bar <= BLACK;
                    when others => Color_bar <= BLACK;
                end case;
            else
                Color_bar <= BLACK;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Net_h_trig <= '0';
        elsif rising_edge(I_pxl_clk) then
            if ((De_hcnt(4 downto 0) = "00000") or
                (De_hcnt = unsigned(I_h_res) - 1)) and Pout_de_dn(1) = '1' then
                Net_h_trig <= '1';
            else
                Net_h_trig <= '0';
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Net_v_trig <= '0';
        elsif rising_edge(I_pxl_clk) then
            if ((De_vcnt(4 downto 0) = "00000") or
                (De_vcnt = unsigned(I_v_res) - 1)) and Pout_de_dn(1) = '1' then
                Net_v_trig <= '1';
            else
                Net_v_trig <= '0';
            end if;
        end if;
    end process;

    Net_pos <= Net_v_trig & Net_h_trig;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Net_grid <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            if Pout_de_dn(2) = '1' then
                case Net_pos is
                    when "00" => Net_grid <= BLACK;
                    when "01" => Net_grid <= RED;
                    when "10" => Net_grid <= RED;
                    when "11" => Net_grid <= RED;
                    when others => Net_grid <= BLACK;
                end case;
            else
                Net_grid <= BLACK;
            end if;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Gray <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            Gray <= std_logic_vector(De_hcnt(7 downto 0)) &
                    std_logic_vector(De_hcnt(7 downto 0)) &
                    std_logic_vector(De_hcnt(7 downto 0));
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Gray_d1 <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            Gray_d1 <= Gray;
        end if;
    end process;

    Single_color <= I_single_b & I_single_g & I_single_r;
    Data_sel <= Color_bar;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Data_tmp <= (others => '0');
        elsif rising_edge(I_pxl_clk) then
            Data_tmp <= Data_sel;
        end if;
    end process;

    O_data_r <= Data_tmp(7 downto 0);
    O_data_g <= Data_tmp(15 downto 8);
    O_data_b <= Data_tmp(23 downto 16);
end architecture;
