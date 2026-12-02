library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity synthetic_camera_hdmi_top is
    port (
        clk27, key2_n          : in    std_logic;
        led_n                  : out   std_logic;
        O_hpram_ck, O_hpram_ck_n, O_hpram_cs_n, O_hpram_reset_n :
                                 out   std_logic_vector(0 downto 0);
        IO_hpram_dq            : inout std_logic_vector(7 downto 0);
        IO_hpram_rwds          : inout std_logic_vector(0 downto 0);
        tmds_clk_p, tmds_clk_n  : out   std_logic;
        tmds_data_p, tmds_data_n : out  std_logic_vector(2 downto 0)
    );
end entity;

architecture rtl of synthetic_camera_hdmi_top is
    component video_pll is
        port (clkout, clkoutd3, lock : out std_logic; clkin : in std_logic);
    end component;
    component hyperram_pll is
        port (clkout, lock, clkoutd : out std_logic; clkin : in std_logic);
    end component;
    component Gowin_CLKDIV is
        port (clkout : out std_logic; hclkin, resetn : in std_logic);
    end component;
    component hdmi_phy is
        port (
            pixel_clk, serial_clk, reset : in std_logic;
            blue, green, red : in std_logic_vector(9 downto 0);
            tmds_clk_p, tmds_clk_n : out std_logic;
            tmds_data_p, tmds_data_n : out std_logic_vector(2 downto 0)
        );
    end component;
    component HyperRAM_Memory_Interface_Top is
        port (
            clk, memory_clk, pll_lock, rst_n : in std_logic;
            O_hpram_ck, O_hpram_ck_n : out std_logic_vector(0 downto 0);
            IO_hpram_dq : inout std_logic_vector(7 downto 0);
            IO_hpram_rwds : inout std_logic_vector(0 downto 0);
            O_hpram_cs_n, O_hpram_reset_n : out std_logic_vector(0 downto 0);
            wr_data : in std_logic_vector(31 downto 0);
            rd_data : out std_logic_vector(31 downto 0);
            rd_data_valid : out std_logic;
            addr : in std_logic_vector(21 downto 0);
            cmd, cmd_en : in std_logic;
            init_calib, clk_out : out std_logic;
            data_mask : in std_logic_vector(3 downto 0)
        );
    end component;

    signal clk126, clk42, clk96, clk24, pixel_clk, user_clk : std_logic;
    signal board_enable, board_run, video_lock, memory_lock : std_logic;
    signal clocks_ready, memory_ready : std_logic;
    signal source_rst_n, memory_rst_n, pixel_rst_n, phy_reset : std_logic;
    signal source_enable, pattern_running : std_logic := '0';
    signal dvp_vsync, dvp_href : std_logic;
    signal dvp_data : std_logic_vector(7 downto 0);

    signal init_calib, mem_cmd, mem_cmd_en, mem_rd_valid : std_logic;
    signal mem_addr : std_logic_vector(21 downto 0);
    signal wr_word, rd_word : std_logic_vector(31 downto 0);

    signal video_rgb : std_logic_vector(23 downto 0);
    signal video_de, video_hs, video_vs : std_logic;
    signal tmds_control : std_logic_vector(1 downto 0);
    signal symbol_red, symbol_green, symbol_blue : std_logic_vector(9 downto 0);
    signal source_fault, memory_fault, video_fault : std_logic;
    signal source_fault_pixel, memory_fault_pixel : std_logic_vector(1 downto 0) := "00";
    signal shown_frames : unsigned(7 downto 0);
    attribute async_reg : string;
    attribute async_reg of source_fault_pixel, memory_fault_pixel : signal is "true";
begin
    board_enable <= key2_n and video_lock;
    u_board_reset : entity work.reset_release port map (clk42, board_enable, board_run);
    u_video_pll : video_pll port map (clk126, clk42, video_lock, clk27);
    u_memory_pll : hyperram_pll port map (clk96, memory_lock, clk24, clk42);

    clocks_ready <= board_run and memory_lock;
    memory_ready <= clocks_ready and init_calib;
    u_divide_pixel : Gowin_CLKDIV port map (pixel_clk, clk126, clocks_ready);
    u_source_reset : entity work.reset_release port map (clk24, memory_ready, source_rst_n);
    u_memory_reset : entity work.reset_release port map (user_clk, memory_ready, memory_rst_n);
    u_video_reset : entity work.reset_release port map (pixel_clk, clocks_ready, pixel_rst_n);

    -- Power-on starts the pattern once the first capture slot is ready.
    -- Thereafter PCLK/VSYNC/HREF keep running regardless of FIFO occupancy.
    process(clk24, source_rst_n)
    begin
        if source_rst_n = '0' then
            pattern_running <= '0';
        elsif rising_edge(clk24) then
            pattern_running <= pattern_running or source_enable;
        end if;
    end process;

    u_pattern : entity work.gc0308_test_pattern
        port map (
            pclk => clk24, rst_n => pattern_running, vsync_o => dvp_vsync,
            href_o => dvp_href, data_o => dvp_data, frame_start_o => open
        );

    u_pipeline : entity work.camera_hdmi_pipeline
        port map (
            source_clk => clk24, mem_clk => user_clk, pixel_clk => pixel_clk,
            source_rst_n => source_rst_n, mem_rst_n => memory_rst_n, pixel_rst_n => pixel_rst_n,
            dvp_vsync_i => dvp_vsync, dvp_href_i => dvp_href, dvp_data_i => dvp_data,
            source_enable_o => source_enable, mem_addr_o => mem_addr, mem_cmd_o => mem_cmd,
            mem_cmd_en_o => mem_cmd_en, mem_wr_data_o => wr_word, mem_rd_data_i => rd_word,
            mem_rd_valid_i => mem_rd_valid, video_data_o => video_rgb,
            video_de_o => video_de, video_hs_o => video_hs, video_vs_o => video_vs,
            offered_frames_o => open, skipped_frames_o => open, written_frames_o => open,
            shown_frames_o => shown_frames, source_fault_o => source_fault,
            mem_fault_o => memory_fault, video_fault_o => video_fault
        );

    u_hyperram : HyperRAM_Memory_Interface_Top
        port map (
            clk => clk24, memory_clk => clk96, pll_lock => memory_lock, rst_n => clocks_ready,
            O_hpram_ck => O_hpram_ck, O_hpram_ck_n => O_hpram_ck_n,
            IO_hpram_dq => IO_hpram_dq, IO_hpram_rwds => IO_hpram_rwds,
            O_hpram_cs_n => O_hpram_cs_n, O_hpram_reset_n => O_hpram_reset_n,
            wr_data => wr_word, rd_data => rd_word, rd_data_valid => mem_rd_valid, addr => mem_addr,
            cmd => mem_cmd, cmd_en => mem_cmd_en, init_calib => init_calib, clk_out => user_clk,
            data_mask => x"0"
        );

    tmds_control <= video_vs & video_hs;
    u_blue : entity work.svo_tmds
        port map (pixel_clk, pixel_rst_n, video_de, tmds_control, video_rgb(7 downto 0), symbol_blue);
    u_green : entity work.svo_tmds
        port map (pixel_clk, pixel_rst_n, video_de, "00", video_rgb(15 downto 8), symbol_green);
    u_red : entity work.svo_tmds
        port map (pixel_clk, pixel_rst_n, video_de, "00", video_rgb(23 downto 16), symbol_red);

    phy_reset <= not pixel_rst_n;
    u_hdmi : hdmi_phy
        port map (pixel_clk, clk126, phy_reset, symbol_blue, symbol_green, symbol_red,
                  tmds_clk_p, tmds_clk_n, tmds_data_p, tmds_data_n);

    process(pixel_clk, pixel_rst_n)
    begin
        if pixel_rst_n = '0' then
            source_fault_pixel <= "00";
            memory_fault_pixel <= "00";
        elsif rising_edge(pixel_clk) then
            source_fault_pixel <= source_fault_pixel(0) & source_fault;
            memory_fault_pixel <= memory_fault_pixel(0) & memory_fault;
        end if;
    end process;

    -- Off while starting, flashes during successful replay, solid on a fault.
    led_n <= not (shown_frames(4) or source_fault_pixel(1) or
                  memory_fault_pixel(1) or video_fault);
end architecture;
