library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity video_top is
    port (
        I_clk           : in    std_logic;
        I_rst_n         : in    std_logic;
        O_led           : out   std_logic_vector(1 downto 0);
        SDA             : inout std_logic;
        SCL             : inout std_logic;
        VSYNC           : in    std_logic;
        HREF            : in    std_logic;
        PIXDATA         : in    std_logic_vector(9 downto 0);
        PIXCLK          : in    std_logic;
        XCLK            : out   std_logic;
        O_hpram_ck      : out   std_logic_vector(0 downto 0);
        O_hpram_ck_n    : out   std_logic_vector(0 downto 0);
        O_hpram_cs_n    : out   std_logic_vector(0 downto 0);
        O_hpram_reset_n : out   std_logic_vector(0 downto 0);
        IO_hpram_dq     : inout std_logic_vector(7 downto 0);
        IO_hpram_rwds   : inout std_logic_vector(0 downto 0);
        O_tmds_clk_p    : out   std_logic;
        O_tmds_clk_n    : out   std_logic;
        O_tmds_data_p   : out   std_logic_vector(2 downto 0);
        O_tmds_data_n   : out   std_logic_vector(2 downto 0);
        key             : in    std_logic
    );
end entity;

architecture rtl of video_top is
    component Video_Frame_Buffer_Top is
        port (
            I_rst_n, I_dma_clk : in std_logic;
            I_wr_halt, I_rd_halt : in std_logic_vector(0 downto 0);
            I_vin0_clk, I_vin0_vs_n, I_vin0_de : in std_logic;
            I_vin0_data : in std_logic_vector(15 downto 0);
            O_vin0_fifo_full : out std_logic;
            I_vout0_clk, I_vout0_vs_n, I_vout0_de : in std_logic;
            O_vout0_den : out std_logic;
            O_vout0_data : out std_logic_vector(15 downto 0);
            O_vout0_fifo_empty : out std_logic;
            O_cmd, O_cmd_en : out std_logic;
            O_addr : out std_logic_vector(21 downto 0);
            O_wr_data : out std_logic_vector(31 downto 0);
            O_data_mask : out std_logic_vector(3 downto 0);
            I_rd_data_valid : in std_logic;
            I_rd_data : in std_logic_vector(31 downto 0);
            I_init_calib : in std_logic
        );
    end component;

    component HyperRAM_Memory_Interface_Top is
        port (
            clk, memory_clk, pll_lock, rst_n : in std_logic;
            O_hpram_ck, O_hpram_ck_n, O_hpram_cs_n, O_hpram_reset_n : out std_logic_vector(0 downto 0);
            IO_hpram_rwds : inout std_logic_vector(0 downto 0);
            IO_hpram_dq : inout std_logic_vector(7 downto 0);
            wr_data : in std_logic_vector(31 downto 0);
            rd_data : out std_logic_vector(31 downto 0);
            rd_data_valid : out std_logic;
            addr : in std_logic_vector(21 downto 0);
            cmd, cmd_en : in std_logic;
            clk_out : out std_logic;
            data_mask : in std_logic_vector(3 downto 0);
            init_calib : out std_logic
        );
    end component;

    component GW_PLLVR is
        port (clkout : out std_logic; lock : out std_logic; clkin : in std_logic);
    end component;
    component TMDS_PLLVR is
        port (clkin : in std_logic; clkout : out std_logic; clkoutd : out std_logic; lock : out std_logic);
    end component;
    component CLKDIV is
        generic (DIV_MODE : string := "5");
        port (RESETN : in std_logic; HCLKIN : in std_logic; CLKOUT : out std_logic; CALIB : in std_logic);
    end component;
    component DVI_TX_Top is
        port (
            I_rst_n, I_serial_clk, I_rgb_clk, I_rgb_vs, I_rgb_hs, I_rgb_de : in std_logic;
            I_rgb_r, I_rgb_g, I_rgb_b : in std_logic_vector(7 downto 0);
            O_tmds_clk_p, O_tmds_clk_n : out std_logic;
            O_tmds_data_p, O_tmds_data_n : out std_logic_vector(2 downto 0)
        );
    end component;

    signal run_cnt : unsigned(31 downto 0);
    signal running : std_logic;

    signal tp0_vs_in, tp0_hs_in, tp0_de_in : std_logic;
    signal tp0_data_r, tp0_data_g, tp0_data_b : std_logic_vector(7 downto 0);
    signal vs_r : std_logic;
    signal cnt_vs : unsigned(9 downto 0);

    signal pixdata_d1 : std_logic_vector(9 downto 0);
    signal hcnt : std_logic;
    signal cam_data : std_logic_vector(15 downto 0);

    signal ch0_vfb_clk_in, ch0_vfb_vs_in, ch0_vfb_de_in : std_logic;
    signal ch0_vfb_data_in : std_logic_vector(15 downto 0);

    signal syn_off0_re, syn_off0_vs, syn_off0_hs : std_logic;
    signal off0_syn_de : std_logic;
    signal off0_syn_data : std_logic_vector(15 downto 0);

    signal dma_clk, memory_clk, mem_pll_lock : std_logic;
    signal cmd, cmd_en : std_logic;
    signal addr : std_logic_vector(21 downto 0);
    signal wr_data, rd_data : std_logic_vector(31 downto 0);
    signal data_mask : std_logic_vector(3 downto 0);
    signal rd_data_valid, init_calib : std_logic;

    signal rgb_vs, rgb_hs, rgb_de : std_logic;
    signal rgb_data : std_logic_vector(23 downto 0);
    signal serial_clk, pll_lock, hdmi_rst_n, pix_clk, clk_12M : std_logic;
    signal sys_resetn, key_flag_sig : std_logic;
    signal out_de : std_logic;

    constant N : integer := 2;
    signal Pout_hs_dn, Pout_vs_dn, Pout_de_dn : std_logic_vector(N-1 downto 0);
begin
    -- LED test
    process(I_clk, sys_resetn)
    begin
        if sys_resetn = '0' then
            run_cnt <= (others => '0');
        elsif rising_edge(I_clk) then
            if run_cnt >= to_unsigned(27000000, 32) then
                run_cnt <= (others => '0');
            else
                run_cnt <= run_cnt + 1;
            end if;
        end if;
    end process;

    running <= '1' when run_cnt < to_unsigned(13500000, 32) else '0';
    O_led(0) <= running;
    O_led(1) <= not init_calib;
    XCLK <= clk_12M;

    testpattern_inst : entity work.testpattern
        port map (
            I_pxl_clk => I_clk, I_rst_n => sys_resetn,
            I_mode => '0' & std_logic_vector(cnt_vs(7 downto 6)),
            I_single_r => x"00", I_single_g => x"FF", I_single_b => x"00",
            I_h_total => std_logic_vector(to_unsigned(1650, 12)),
            I_h_sync => std_logic_vector(to_unsigned(40, 12)),
            I_h_bporch => std_logic_vector(to_unsigned(220, 12)),
            I_h_res => std_logic_vector(to_unsigned(640, 12)),
            I_v_total => std_logic_vector(to_unsigned(750, 12)),
            I_v_sync => std_logic_vector(to_unsigned(5, 12)),
            I_v_bporch => std_logic_vector(to_unsigned(20, 12)),
            I_v_res => std_logic_vector(to_unsigned(480, 12)),
            I_hs_pol => '1', I_vs_pol => '1',
            O_de => tp0_de_in, O_hs => tp0_hs_in, O_vs => tp0_vs_in,
            O_data_r => tp0_data_r, O_data_g => tp0_data_g, O_data_b => tp0_data_b
        );

    process(I_clk)
    begin
        if rising_edge(I_clk) then
            vs_r <= tp0_vs_in;
        end if;
    end process;

    process(I_clk, sys_resetn)
    begin
        if sys_resetn = '0' then
            cnt_vs <= (others => '0');
        elsif rising_edge(I_clk) then
            if cnt_vs = to_unsigned(1023, 10) then
                cnt_vs <= cnt_vs;
            elsif vs_r = '1' and tp0_vs_in = '0' then
                cnt_vs <= cnt_vs + 1;
            else
                cnt_vs <= cnt_vs;
            end if;
        end if;
    end process;

    u_Reset_Sync : entity work.Reset_Sync
        port map (resetn => sys_resetn, ext_reset => (I_rst_n and pll_lock), clk => I_clk);

    u_OV2640_Controller : entity work.OV2640_Controller
        port map (
            clk => clk_12M, resend => '0', config_finished => open,
            sioc => SCL, siod => SDA, reset => open, pwdn => open
        );

    process(PIXCLK, sys_resetn)
    begin
        if sys_resetn = '0' then
            pixdata_d1 <= (others => '0');
        elsif rising_edge(PIXCLK) then
            pixdata_d1 <= PIXDATA;
        end if;
    end process;

    process(PIXCLK, sys_resetn)
    begin
        if sys_resetn = '0' then
            hcnt <= '0';
        elsif rising_edge(PIXCLK) then
            if HREF = '1' then hcnt <= not hcnt;
            else hcnt <= '0'; end if;
        end if;
    end process;

    cam_data <= PIXDATA(9 downto 5) & PIXDATA(9 downto 4) & PIXDATA(9 downto 5);

    ch0_vfb_clk_in <= I_clk when key_flag_sig = '1' else PIXCLK;
    ch0_vfb_vs_in <= not tp0_vs_in when key_flag_sig = '1' else VSYNC;
    ch0_vfb_de_in <= tp0_de_in when key_flag_sig = '1' else HREF;
    ch0_vfb_data_in <= tp0_data_r(7 downto 3) & tp0_data_g(7 downto 2) & tp0_data_b(7 downto 3)
                       when key_flag_sig = '1' else cam_data;

    key_flag_inst : entity work.key_flag
        port map (clk => I_clk, rst_n => I_rst_n, key => key, key_flag => key_flag_sig);

    Video_Frame_Buffer_Top_inst : Video_Frame_Buffer_Top
        port map (
            I_rst_n => init_calib, I_dma_clk => dma_clk, I_wr_halt => "0", I_rd_halt => "0",
            I_vin0_clk => ch0_vfb_clk_in, I_vin0_vs_n => ch0_vfb_vs_in,
            I_vin0_de => ch0_vfb_de_in, I_vin0_data => ch0_vfb_data_in,
            O_vin0_fifo_full => open,
            I_vout0_clk => pix_clk, I_vout0_vs_n => not syn_off0_vs, I_vout0_de => syn_off0_re,
            O_vout0_den => off0_syn_de, O_vout0_data => off0_syn_data,
            O_vout0_fifo_empty => open,
            O_cmd => cmd, O_cmd_en => cmd_en, O_addr => addr, O_wr_data => wr_data,
            O_data_mask => data_mask, I_rd_data_valid => rd_data_valid,
            I_rd_data => rd_data, I_init_calib => init_calib
        );

    GW_PLLVR_inst : GW_PLLVR
        port map (clkout => memory_clk, lock => mem_pll_lock, clkin => I_clk);

    HyperRAM_Memory_Interface_Top_inst : HyperRAM_Memory_Interface_Top
        port map (
            clk => I_clk, memory_clk => memory_clk, pll_lock => mem_pll_lock,
            rst_n => sys_resetn, O_hpram_ck => O_hpram_ck, O_hpram_ck_n => O_hpram_ck_n,
            IO_hpram_rwds => IO_hpram_rwds, IO_hpram_dq => IO_hpram_dq,
            O_hpram_reset_n => O_hpram_reset_n, O_hpram_cs_n => O_hpram_cs_n,
            wr_data => wr_data, rd_data => rd_data, rd_data_valid => rd_data_valid,
            addr => addr, cmd => cmd, cmd_en => cmd_en, clk_out => dma_clk,
            data_mask => data_mask, init_calib => init_calib
        );

    syn_gen_inst : entity work.syn_gen
        port map (
            I_pxl_clk => pix_clk, I_rst_n => hdmi_rst_n,
            I_h_total => std_logic_vector(to_unsigned(1650, 16)),
            I_h_sync => std_logic_vector(to_unsigned(40, 16)),
            I_h_bporch => std_logic_vector(to_unsigned(220, 16)),
            I_h_res => std_logic_vector(to_unsigned(1280, 16)),
            I_v_total => std_logic_vector(to_unsigned(750, 16)),
            I_v_sync => std_logic_vector(to_unsigned(5, 16)),
            I_v_bporch => std_logic_vector(to_unsigned(20, 16)),
            I_v_res => std_logic_vector(to_unsigned(720, 16)),
            I_rd_hres => std_logic_vector(to_unsigned(640, 16)),
            I_rd_vres => std_logic_vector(to_unsigned(480, 16)),
            I_hs_pol => '1', I_vs_pol => '1',
            O_rden => syn_off0_re, O_de => out_de,
            O_hs => syn_off0_hs, O_vs => syn_off0_vs
        );

    process(pix_clk, hdmi_rst_n)
    begin
        if hdmi_rst_n = '0' then
            Pout_hs_dn <= (others => '1');
            Pout_vs_dn <= (others => '1');
            Pout_de_dn <= (others => '0');
        elsif rising_edge(pix_clk) then
            Pout_hs_dn <= Pout_hs_dn(N-2 downto 0) & syn_off0_hs;
            Pout_vs_dn <= Pout_vs_dn(N-2 downto 0) & syn_off0_vs;
            Pout_de_dn <= Pout_de_dn(N-2 downto 0) & out_de;
        end if;
    end process;

    rgb_data <= off0_syn_data(15 downto 11) & "000" &
                off0_syn_data(10 downto 5) & "00" &
                off0_syn_data(4 downto 0) & "000"
                when off0_syn_de = '1' else x"0000FF";
    rgb_vs <= Pout_vs_dn(N-1);
    rgb_hs <= Pout_hs_dn(N-1);
    rgb_de <= Pout_de_dn(N-1);

    TMDS_PLLVR_inst : TMDS_PLLVR
        port map (clkin => I_clk, clkout => serial_clk, clkoutd => clk_12M, lock => pll_lock);

    hdmi_rst_n <= sys_resetn and pll_lock;

    u_clkdiv : CLKDIV
        generic map (DIV_MODE => "5")
        port map (RESETN => hdmi_rst_n, HCLKIN => serial_clk, CLKOUT => pix_clk, CALIB => '1');

    DVI_TX_Top_inst : DVI_TX_Top
        port map (
            I_rst_n => hdmi_rst_n, I_serial_clk => serial_clk, I_rgb_clk => pix_clk,
            I_rgb_vs => rgb_vs, I_rgb_hs => rgb_hs, I_rgb_de => rgb_de,
            I_rgb_r => rgb_data(23 downto 16), I_rgb_g => rgb_data(15 downto 8),
            I_rgb_b => rgb_data(7 downto 0),
            O_tmds_clk_p => O_tmds_clk_p, O_tmds_clk_n => O_tmds_clk_n,
            O_tmds_data_p => O_tmds_data_p, O_tmds_data_n => O_tmds_data_n
        );
end architecture;
