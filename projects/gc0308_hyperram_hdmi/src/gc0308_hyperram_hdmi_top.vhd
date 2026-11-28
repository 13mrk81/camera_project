library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gc0308_hyperram_hdmi_top is
    port (
        clk8 : in std_logic;
        hdmi_ref_clk : in std_logic;
        key2_n_i : in std_logic;
        cam_clk : out std_logic;
        cam_sda : inout std_logic;
        cam_scl : inout std_logic;
        cam_pclk : in std_logic;
        cam_vsync : in std_logic;
        cam_hsync : in std_logic;
        cam_pix_data : in std_logic_vector(7 downto 0);
        O_hpram_ck : out std_logic_vector(0 downto 0);
        O_hpram_ck_n : out std_logic_vector(0 downto 0);
        IO_hpram_dq : inout std_logic_vector(7 downto 0);
        IO_hpram_rwds : inout std_logic_vector(0 downto 0);
        O_hpram_cs_n : out std_logic_vector(0 downto 0);
        O_hpram_reset_n : out std_logic_vector(0 downto 0);
        O_tmds_clk_p  : out std_logic;
        O_tmds_clk_n  : out std_logic;
        O_tmds_data_p : out std_logic_vector(2 downto 0);
        O_tmds_data_n : out std_logic_vector(2 downto 0)
    );
end entity;

architecture rtl of gc0308_hyperram_hdmi_top is
    component Gowin_PLLVR is port(clkout : out std_logic; lock : out std_logic; clkin : in std_logic); end component;
    component Gowin_CLKDIV is port(clkout : out std_logic; hclkin : in std_logic; resetn : in std_logic); end component;
    component svo_stream_tx is
        port (
            clk_pixel : in std_logic; clk_5x_pixel : in std_logic;
            resetn : in std_logic; pll_locked : in std_logic;
            pixel_valid_i : in std_logic; pixel_ready_o : out std_logic;
            pixel_data_i : in std_logic_vector(23 downto 0); pixel_sof_i : in std_logic;
            O_tmds_clk_p : out std_logic; O_tmds_clk_n : out std_logic;
            O_tmds_data_p : out std_logic_vector(2 downto 0);
            O_tmds_data_n : out std_logic_vector(2 downto 0)
        );
    end component;
    component HyperRAM_Memory_Interface_Top is
        port (
            clk : in std_logic; memory_clk : in std_logic; pll_lock : in std_logic; rst_n : in std_logic;
            O_hpram_ck : out std_logic_vector(0 downto 0);
            O_hpram_ck_n : out std_logic_vector(0 downto 0);
            IO_hpram_dq : inout std_logic_vector(7 downto 0);
            IO_hpram_rwds : inout std_logic_vector(0 downto 0);
            O_hpram_cs_n : out std_logic_vector(0 downto 0);
            O_hpram_reset_n : out std_logic_vector(0 downto 0);
            wr_data : in std_logic_vector(31 downto 0);
            rd_data : out std_logic_vector(31 downto 0);
            rd_data_valid : out std_logic;
            addr : in std_logic_vector(21 downto 0);
            cmd : in std_logic;
            cmd_en : in std_logic;
            init_calib : out std_logic;
            clk_out : out std_logic;
            data_mask : in std_logic_vector(3 downto 0)
        );
    end component;

    signal rst_meta, rst_n : std_logic := '0';
    signal clk24, clk96, clk126, clk_pixel, pll_locked, hyperram_pll_locked : std_logic;
    signal hyperram_rst_n : std_logic;
    signal usr_clk, init_calib, ip_rst_n : std_logic;
    signal usr_rst_meta, usr_rst_n : std_logic := '0';
    signal pixel_rst_meta, pixel_rst_n : std_logic := '0';
    signal cam_ctrl_rst_meta, cam_ctrl_rst_n : std_logic := '0';
    signal cam_pclk_rst_meta, cam_pclk_rst_n : std_logic := '0';

    signal cam_clk_i, cam_frame_start, cam_frame_done, cam_frame_error : std_logic;
    signal cam_byte : std_logic_vector(7 downto 0);
    signal cam_byte_valid, cam_config_done, cam_config_pass : std_logic;
    signal cam_line_count : std_logic_vector(9 downto 0);
    signal cam_line_bytes : std_logic_vector(10 downto 0);

    signal packed_word : std_logic_vector(31 downto 0);
    signal packed_valid, packed_done, packed_error : std_logic;
    signal packed_bytes, packed_words : unsigned(31 downto 0);
    signal in_fifo_full, in_fifo_empty, in_fifo_rd_valid : std_logic;
    signal in_fifo_wr_level, in_fifo_rd_level : unsigned(11 downto 0);
    signal input_fifo_wr_en : std_logic;
    signal in_fifo_rd_en : std_logic;
    signal in_fifo_data : std_logic_vector(31 downto 0);
    signal in_fifo_overflow : std_logic := '0';

    signal cam_frame_start_usr, packed_done_usr : std_logic;
    signal packed_error_meta, packed_error_usr : std_logic := '0';
    signal cam_error_meta, cam_error_usr : std_logic := '0';
    signal overflow_meta, overflow_usr : std_logic := '0';
    signal display_done_usr : std_logic;

    signal capture_enable, writer_start, reader_start, display_valid : std_logic;
    signal writer_base, reader_base : std_logic_vector(21 downto 0);
    signal writer_req, writer_ready, writer_busy, writer_done, writer_error : std_logic;
    signal writer_addr : std_logic_vector(21 downto 0);
    signal writer_data : std_logic_vector(255 downto 0);
    signal writer_words : unsigned(31 downto 0);
    signal writer_capture_error : std_logic;

    signal reader_req, reader_ready, reader_done, reader_error : std_logic;
    signal reader_addr : std_logic_vector(21 downto 0);
    signal reader_data : std_logic_vector(31 downto 0);
    signal reader_data_valid, reader_fifo_wr_en, reader_fifo_full : std_logic;
    signal reader_fifo_data : std_logic_vector(31 downto 0);
    signal reader_fifo_level : unsigned(9 downto 0);
    signal reader_words : unsigned(31 downto 0);

    signal mem_addr : std_logic_vector(21 downto 0);
    signal mem_cmd, mem_cmd_en : std_logic;
    signal mem_wr_data, mem_rd_data : std_logic_vector(31 downto 0);
    signal mem_rd_valid, arb_busy, arb_error : std_logic;
    signal data_mask : std_logic_vector(3 downto 0);

    signal out_fifo_full, out_fifo_empty, out_fifo_rd_valid : std_logic;
    signal out_fifo_wr_level, out_fifo_rd_level : unsigned(9 downto 0);
    signal out_fifo_rd_en : std_logic;
    signal out_fifo_data : std_logic_vector(31 downto 0);

    signal stream_start : std_logic := '0';
    signal stream_start_armed : std_logic := '1';
    signal stream_pixel_valid, stream_pixel_ready, stream_sof, stream_done, stream_error : std_logic;
    signal stream_pixel_data : std_logic_vector(23 downto 0);
    signal stream_done_usr : std_logic;
    signal slot_error : std_logic;
    signal fault_summary : std_logic;

    -- Keep synchronizer stages identifiable to synthesis and timing tools.
    attribute async_reg : string;
    attribute async_reg of usr_rst_meta : signal is "true";
    attribute async_reg of usr_rst_n : signal is "true";
    attribute async_reg of pixel_rst_meta : signal is "true";
    attribute async_reg of pixel_rst_n : signal is "true";
    attribute async_reg of cam_ctrl_rst_meta : signal is "true";
    attribute async_reg of cam_ctrl_rst_n : signal is "true";
    attribute async_reg of cam_pclk_rst_meta : signal is "true";
    attribute async_reg of cam_pclk_rst_n : signal is "true";
    attribute async_reg of packed_error_meta : signal is "true";
    attribute async_reg of packed_error_usr : signal is "true";
    attribute async_reg of cam_error_meta : signal is "true";
    attribute async_reg of cam_error_usr : signal is "true";
    attribute async_reg of overflow_meta : signal is "true";
    attribute async_reg of overflow_usr : signal is "true";
begin
    process(clk8, key2_n_i)
    begin
        if key2_n_i='0' then rst_meta<='0'; rst_n<='0';
        elsif rising_edge(clk8) then rst_meta<='1'; rst_n<=rst_meta;
        end if;
    end process;

    u_pll_video : Gowin_PLLVR port map(clkout=>clk126, lock=>pll_locked, clkin=>hdmi_ref_clk);
    -- One PLL from 8 MHz generates 96 MHz for HyperRAM and CLKOUTD /4 = 24 MHz for GC0308/SCCB.
    u_pll_hyperram : entity work.Gowin_PLLVR_HYPERRAM(Behavioral)
        port map(clkout=>clk96, clkoutd=>clk24, lock=>hyperram_pll_locked, clkin=>clk8);
    u_div5 : Gowin_CLKDIV port map(clkout=>clk_pixel, hclkin=>clk126, resetn=>ip_rst_n);

    ip_rst_n <= rst_n and pll_locked;
    -- Explicit ties/expressions avoid ambiguous association warnings in Gowin.
    data_mask <= (others => '0');
    input_fifo_wr_en <= packed_valid and not in_fifo_full;
    writer_capture_error <= packed_error_usr or cam_error_usr or overflow_usr;
    hyperram_rst_n <= rst_n and hyperram_pll_locked;

    -- Synchronize reset release separately into the camera-control clock domain.
    process(clk24, hyperram_rst_n)
    begin
        if hyperram_rst_n='0' then
            cam_ctrl_rst_meta<='0';
            cam_ctrl_rst_n<='0';
        elsif rising_edge(clk24) then
            cam_ctrl_rst_meta<='1';
            cam_ctrl_rst_n<=cam_ctrl_rst_meta;
        end if;
    end process;

    -- Asynchronous assertion, synchronous release in the external camera PCLK domain.
    process(cam_pclk, hyperram_rst_n)
    begin
        if hyperram_rst_n='0' then
            cam_pclk_rst_meta<='0';
            cam_pclk_rst_n<='0';
        elsif rising_edge(cam_pclk) then
            cam_pclk_rst_meta<='1';
            cam_pclk_rst_n<=cam_pclk_rst_meta;
        end if;
    end process;

    process(usr_clk, hyperram_rst_n)
    begin
        if hyperram_rst_n='0' then usr_rst_meta<='0'; usr_rst_n<='0';
        elsif rising_edge(usr_clk) then usr_rst_meta<=init_calib; usr_rst_n<=usr_rst_meta;
        end if;
    end process;

    process(clk_pixel, ip_rst_n)
    begin
        if ip_rst_n='0' then pixel_rst_meta<='0'; pixel_rst_n<='0';
        elsif rising_edge(clk_pixel) then pixel_rst_meta<='1'; pixel_rst_n<=pixel_rst_meta;
        end if;
    end process;

    u_camera : entity work.camera_interface
        generic map(G_CLK_FREQ_HZ=>24000000, G_FRAME_WIDTH=>640, G_FRAME_HEIGHT=>480)
        port map(
            clk24=>clk24, clkcam=>cam_clk_i, rst_n=>cam_ctrl_rst_n, rst_trigger=>'1',
            capture_enable_i=>capture_enable,
            cam_sda=>cam_sda, cam_scl=>cam_scl, cam_pclk=>cam_pclk,
            cam_vsync=>cam_vsync, cam_hsync=>cam_hsync, cam_pix_data=>cam_pix_data,
            frame_byte_o=>cam_byte, frame_byte_valid_o=>cam_byte_valid,
            frame_start_o=>cam_frame_start, frame_done_o=>cam_frame_done,
            frame_error_o=>cam_frame_error, config_done_o=>cam_config_done,
            config_pass_o=>cam_config_pass, line_count_o=>cam_line_count,
            line_byte_count_o=>cam_line_bytes
        );
    cam_clk <= cam_clk_i;

    u_packer : entity work.rgb565_live_frame_packer
        generic map(G_FRAME_WIDTH=>640, G_FRAME_HEIGHT=>480)
        port map(
            cam_pclk=>cam_pclk, rst_n=>cam_pclk_rst_n, frame_start_i=>cam_frame_start,
            cam_byte_i=>cam_byte, cam_byte_valid_i=>cam_byte_valid,
            cam_frame_done_i=>cam_frame_done, cam_frame_error_i=>cam_frame_error,
            packed_word_o=>packed_word, packed_valid_o=>packed_valid,
            capture_done_o=>packed_done, capture_error_o=>packed_error,
            byte_count_o=>packed_bytes, word_count_o=>packed_words
        );

    process(cam_pclk, cam_pclk_rst_n)
    begin
        if cam_pclk_rst_n='0' then in_fifo_overflow<='0';
        elsif rising_edge(cam_pclk) then
            if cam_frame_start='1' then in_fifo_overflow<='0';
            elsif packed_valid='1' and in_fifo_full='1' then in_fifo_overflow<='1';
            end if;
        end if;
    end process;

    u_input_fifo : entity work.async_fifo_32
        generic map(G_ADDR_BITS=>11)
        port map(
            wr_rst_n=>cam_pclk_rst_n, rd_rst_n=>usr_rst_n, wr_clk=>cam_pclk,
            wr_en_i=>input_fifo_wr_en, wr_data_i=>packed_word,
            wr_full_o=>in_fifo_full, wr_level_o=>in_fifo_wr_level,
            rd_clk=>usr_clk, rd_en_i=>in_fifo_rd_en, rd_data_o=>in_fifo_data,
            rd_valid_o=>in_fifo_rd_valid, rd_empty_o=>in_fifo_empty,
            rd_level_o=>in_fifo_rd_level
        );

    u_cam_start_cdc : entity work.pulse_toggle_cdc
        port map(src_clk=>cam_pclk, src_rst_n=>cam_pclk_rst_n, src_pulse_i=>cam_frame_start,
                 dst_clk=>usr_clk, dst_rst_n=>usr_rst_n, dst_pulse_o=>cam_frame_start_usr);
    u_packer_done_cdc : entity work.pulse_toggle_cdc
        port map(src_clk=>cam_pclk, src_rst_n=>cam_pclk_rst_n, src_pulse_i=>packed_done,
                 dst_clk=>usr_clk, dst_rst_n=>usr_rst_n, dst_pulse_o=>packed_done_usr);
    u_display_done_cdc : entity work.pulse_toggle_cdc
        port map(src_clk=>clk_pixel, src_rst_n=>pixel_rst_n, src_pulse_i=>stream_done,
                 dst_clk=>usr_clk, dst_rst_n=>usr_rst_n, dst_pulse_o=>display_done_usr);

    process(usr_clk, usr_rst_n)
    begin
        if usr_rst_n='0' then
            packed_error_meta<='0'; packed_error_usr<='0';
            cam_error_meta<='0'; cam_error_usr<='0';
            overflow_meta<='0'; overflow_usr<='0';
        elsif rising_edge(usr_clk) then
            packed_error_meta<=packed_error; packed_error_usr<=packed_error_meta;
            cam_error_meta<=cam_frame_error; cam_error_usr<=cam_error_meta;
            overflow_meta<=in_fifo_overflow; overflow_usr<=overflow_meta;
        end if;
    end process;

    u_slots : entity work.frame_slot_controller
        generic map(G_ADDR_WIDTH=>22, G_SLOT_COUNT=>4, G_SLOT_SPAN=>307200)
        port map(
            clk=>usr_clk, rst_n=>usr_rst_n,
            capture_frame_start_i=>cam_frame_start_usr,
            writer_frame_done_i=>writer_done, display_frame_done_i=>display_done_usr,
            capture_enable_o=>capture_enable,
            writer_start_o=>writer_start, writer_base_addr_o=>writer_base,
            reader_start_o=>reader_start, reader_base_addr_o=>reader_base,
            display_valid_o=>display_valid, error_o=>slot_error
        );

    u_writer : entity work.hyperram_frame_writer
        generic map(G_ADDR_WIDTH=>22, G_TOTAL_WORDS=>153600, G_BURST_WORDS=>8,
                    G_ADDR_STRIDE=>16, G_TIMEOUT_CYCLES=>100000)
        port map(
            clk=>usr_clk, rst_n=>usr_rst_n, init_calib_i=>init_calib,
            start_i=>writer_start, base_addr_i=>writer_base,
            capture_done_i=>packed_done_usr,
            capture_error_i=>writer_capture_error,
            fifo_empty_i=>in_fifo_empty, fifo_rd_en_o=>in_fifo_rd_en,
            fifo_data_i=>in_fifo_data, fifo_valid_i=>in_fifo_rd_valid,
            arb_wr_req_o=>writer_req, arb_wr_ready_i=>writer_ready,
            arb_wr_addr_o=>writer_addr, arb_wr_data_o=>writer_data,
            frame_done_o=>writer_done, busy_o=>writer_busy,
            error_o=>writer_error, words_written_o=>writer_words
        );

    u_reader : entity work.hyperram_frame_reader
        generic map(G_FRAME_WIDTH=>640, G_FRAME_HEIGHT=>480, G_ADDR_WIDTH=>22,
                    G_BURST_WORDS=>8, G_BURST_ADDR_STRIDE=>16,
                    G_FIFO_ADDR_BITS=>9, G_FIFO_SAFETY_MARGIN=>16)
        port map(
            clk=>usr_clk, rst_n=>usr_rst_n, frame_start_i=>reader_start,
            frame_base_addr_i=>reader_base,
            rd_cmd_valid_o=>reader_req, rd_cmd_ready_i=>reader_ready,
            rd_cmd_addr_o=>reader_addr, rd_data_i=>reader_data,
            rd_data_valid_i=>reader_data_valid,
            fifo_wr_en_o=>reader_fifo_wr_en, fifo_wr_data_o=>reader_fifo_data,
            fifo_wr_full_i=>reader_fifo_full, fifo_wr_level_i=>reader_fifo_level,
            frame_read_done_o=>reader_done, error_o=>reader_error,
            words_read_o=>reader_words
        );

    u_output_fifo : entity work.async_fifo_32
        generic map(G_ADDR_BITS=>9)
        port map(
            wr_rst_n=>usr_rst_n, rd_rst_n=>pixel_rst_n, wr_clk=>usr_clk,
            wr_en_i=>reader_fifo_wr_en, wr_data_i=>reader_fifo_data,
            wr_full_o=>reader_fifo_full, wr_level_o=>reader_fifo_level,
            rd_clk=>clk_pixel, rd_en_i=>out_fifo_rd_en, rd_data_o=>out_fifo_data,
            rd_valid_o=>out_fifo_rd_valid, rd_empty_o=>out_fifo_empty,
            rd_level_o=>out_fifo_rd_level
        );

    u_arbiter : entity work.hyperram_burst_arbiter
        generic map(G_ADDR_WIDTH=>22, G_BURST_WORDS=>8,
                    G_CMD_INTERVAL_CYCLES=>21, G_READS_PER_WRITE=>2)
        port map(
            clk=>usr_clk, rst_n=>usr_rst_n,
            wr_req_i=>writer_req, wr_ready_o=>writer_ready,
            wr_addr_i=>writer_addr, wr_data_i=>writer_data,
            rd_req_i=>reader_req, rd_ready_o=>reader_ready, rd_addr_i=>reader_addr,
            rd_data_o=>reader_data, rd_data_valid_o=>reader_data_valid,
            mem_addr_o=>mem_addr, mem_cmd_o=>mem_cmd, mem_cmd_en_o=>mem_cmd_en,
            mem_wr_data_o=>mem_wr_data, mem_rd_data_i=>mem_rd_data,
            mem_rd_data_valid_i=>mem_rd_valid, busy_o=>arb_busy, error_o=>arb_error
        );

    u_hyperram : HyperRAM_Memory_Interface_Top
        port map(
            clk=>clk24, memory_clk=>clk96, pll_lock=>hyperram_pll_locked, rst_n=>hyperram_rst_n,
            O_hpram_ck=>O_hpram_ck, O_hpram_ck_n=>O_hpram_ck_n,
            IO_hpram_dq=>IO_hpram_dq, IO_hpram_rwds=>IO_hpram_rwds,
            O_hpram_cs_n=>O_hpram_cs_n, O_hpram_reset_n=>O_hpram_reset_n,
            wr_data=>mem_wr_data, rd_data=>mem_rd_data, rd_data_valid=>mem_rd_valid,
            addr=>mem_addr, cmd=>mem_cmd, cmd_en=>mem_cmd_en,
            init_calib=>init_calib, clk_out=>usr_clk, data_mask=>data_mask
        );

    process(clk_pixel, pixel_rst_n)
    begin
        if pixel_rst_n='0' then stream_start<='0'; stream_start_armed<='1';
        elsif rising_edge(clk_pixel) then
            stream_start<='0';
            if stream_done='1' then stream_start_armed<='1';
            elsif stream_start_armed='1' and out_fifo_rd_level>=to_unsigned(64,out_fifo_rd_level'length) then
                stream_start<='1'; stream_start_armed<='0';
            end if;
        end if;
    end process;

    u_rgb_stream : entity work.rgb565_fifo_stream
        generic map(G_FRAME_WIDTH=>640, G_FRAME_HEIGHT=>480)
        port map(
            clk=>clk_pixel, rst_n=>pixel_rst_n, frame_start_i=>stream_start,
            fifo_empty_i=>out_fifo_empty, fifo_rd_en_o=>out_fifo_rd_en,
            fifo_data_i=>out_fifo_data, fifo_valid_i=>out_fifo_rd_valid,
            pixel_valid_o=>stream_pixel_valid, pixel_ready_i=>stream_pixel_ready,
            pixel_data_o=>stream_pixel_data, pixel_sof_o=>stream_sof,
            frame_done_o=>stream_done, error_o=>stream_error
        );

    u_svo_stream_tx : svo_stream_tx
        port map (
            clk_pixel=>clk_pixel, clk_5x_pixel=>clk126,
            resetn=>rst_n, pll_locked=>pll_locked,
            pixel_valid_i=>stream_pixel_valid, pixel_ready_o=>stream_pixel_ready,
            pixel_data_i=>stream_pixel_data, pixel_sof_i=>stream_sof,
            O_tmds_clk_p=>O_tmds_clk_p, O_tmds_clk_n=>O_tmds_clk_n,
            O_tmds_data_p=>O_tmds_data_p, O_tmds_data_n=>O_tmds_data_n
        );

    fault_summary <= writer_error or reader_error or arb_error or
                     stream_error or slot_error or packed_error_usr or
                     cam_error_usr or overflow_usr;
end architecture;