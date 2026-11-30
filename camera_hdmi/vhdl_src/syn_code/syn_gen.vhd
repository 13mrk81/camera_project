library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity syn_gen is
    port (
        I_pxl_clk  : in  std_logic;
        I_rst_n    : in  std_logic;
        I_h_total  : in  std_logic_vector(15 downto 0);
        I_h_sync   : in  std_logic_vector(15 downto 0);
        I_h_bporch : in  std_logic_vector(15 downto 0);
        I_h_res    : in  std_logic_vector(15 downto 0);
        I_v_total  : in  std_logic_vector(15 downto 0);
        I_v_sync   : in  std_logic_vector(15 downto 0);
        I_v_bporch : in  std_logic_vector(15 downto 0);
        I_v_res    : in  std_logic_vector(15 downto 0);
        I_rd_hres  : in  std_logic_vector(15 downto 0);
        I_rd_vres  : in  std_logic_vector(15 downto 0);
        I_hs_pol   : in  std_logic;
        I_vs_pol   : in  std_logic;
        O_rden     : out std_logic;
        O_de       : out std_logic;
        O_hs       : out std_logic;
        O_vs       : out std_logic
    );
end entity;

architecture rtl of syn_gen is
    signal V_cnt     : unsigned(15 downto 0);
    signal H_cnt     : unsigned(15 downto 0);
    signal Pout_de_w : std_logic;
    signal Pout_hs_w : std_logic;
    signal Pout_vs_w : std_logic;
    signal Pout_de_dn: std_logic;
    signal Pout_hs_dn: std_logic;
    signal Pout_vs_dn: std_logic;
    signal Rden_w    : std_logic;
    signal Rden_dn   : std_logic;
begin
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

    Pout_de_w <= '1' when
        ((H_cnt >= unsigned(I_h_sync) + unsigned(I_h_bporch)) and
         (H_cnt <= unsigned(I_h_sync) + unsigned(I_h_bporch) + unsigned(I_h_res) - 1)) and
        ((V_cnt >= unsigned(I_v_sync) + unsigned(I_v_bporch)) and
         (V_cnt <= unsigned(I_v_sync) + unsigned(I_v_bporch) + unsigned(I_v_res) - 1))
        else '0';

    Pout_hs_w <= not (
        (H_cnt >= to_unsigned(0, 16)) and
        (H_cnt <= unsigned(I_h_sync) - 1)
    );

    Pout_vs_w <= not (
        (V_cnt >= to_unsigned(0, 16)) and
        (V_cnt <= unsigned(I_v_sync) - 1)
    );

    Rden_w <= '1' when
        ((H_cnt >= unsigned(I_h_sync) + unsigned(I_h_bporch)) and
         (H_cnt <= unsigned(I_h_sync) + unsigned(I_h_bporch) + unsigned(I_rd_hres) - 1)) and
        ((V_cnt >= unsigned(I_v_sync) + unsigned(I_v_bporch)) and
         (V_cnt <= unsigned(I_v_sync) + unsigned(I_v_bporch) + unsigned(I_rd_vres) - 1))
        else '0';

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            Pout_de_dn <= '0';
            Pout_hs_dn <= '1';
            Pout_vs_dn <= '1';
            Rden_dn    <= '0';
        elsif rising_edge(I_pxl_clk) then
            Pout_de_dn <= Pout_de_w;
            Pout_hs_dn <= Pout_hs_w;
            Pout_vs_dn <= Pout_vs_w;
            Rden_dn    <= Rden_w;
        end if;
    end process;

    process(I_pxl_clk, I_rst_n)
    begin
        if I_rst_n = '0' then
            O_de   <= '0';
            O_hs   <= '1';
            O_vs   <= '1';
            O_rden <= '0';
        elsif rising_edge(I_pxl_clk) then
            O_de   <= Pout_de_dn;
            if I_hs_pol = '1' then
                O_hs <= not Pout_hs_dn;
            else
                O_hs <= Pout_hs_dn;
            end if;
            if I_vs_pol = '1' then
                O_vs <= not Pout_vs_dn;
            else
                O_vs <= Pout_vs_dn;
            end if;
            O_rden <= Rden_dn;
        end if;
    end process;
end architecture;
