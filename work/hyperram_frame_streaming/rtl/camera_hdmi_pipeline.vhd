library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Board-independent path. The ports at each end are the GC0308 DVP and the
-- unchanged Gowin HyperRAM user interface; HDMI timing runs in pixel_clk.
entity camera_hdmi_pipeline is
    generic (
        G_INPUT_FIFO_BITS : positive := 10;
        G_REQUIRE_COMPLETE : boolean := false;
        G_BACKGROUND_RGB : std_logic_vector(23 downto 0) := x"000000"
    );
    port (
        source_clk, mem_clk, pixel_clk : in  std_logic;
        source_rst_n, mem_rst_n, pixel_rst_n : in std_logic;
        dvp_vsync_i, dvp_href_i : in  std_logic;
        dvp_data_i              : in  std_logic_vector(7 downto 0);
        source_enable_o         : out std_logic;

        mem_addr_o              : out std_logic_vector(21 downto 0);
        mem_cmd_o, mem_cmd_en_o  : out std_logic;
        mem_wr_data_o           : out std_logic_vector(31 downto 0);
        mem_rd_data_i           : in  std_logic_vector(31 downto 0);
        mem_rd_valid_i          : in  std_logic;

        video_data_o            : out std_logic_vector(23 downto 0);
        video_de_o, video_hs_o, video_vs_o : out std_logic;

        offered_frames_o, skipped_frames_o, written_frames_o, shown_frames_o :
                                  out unsigned(7 downto 0);
        source_fault_o, mem_fault_o, video_fault_o : out std_logic;
        replay_rst_n_i          : in std_logic := '1'
    );
end entity;

architecture rtl of camera_hdmi_pipeline is
    constant C_OUT_FIFO_BITS : positive := 9;
    constant C_PREFILL_WORDS : positive := 256;
    subtype word_t is std_logic_vector(31 downto 0);
    subtype address_t is std_logic_vector(21 downto 0);

    signal capture_enabled, capture_enable_meta, capture_enable_sync : std_logic := '0';
    signal capture_start, capture_end, capture_bad, capture_skipped, overflow, malformed : std_logic;
    signal capture_start_mem, capture_end_mem, replay_done_mem : std_logic;
    signal good_end, good_end_mem, bad_end_mem : std_logic;
    signal prepare, prepare_mem : std_logic;

    signal input_write, input_full, input_read, input_valid, input_empty : std_logic;
    signal input_word, input_data : word_t;
    signal output_write, output_full, output_read, output_valid, output_empty : std_logic;
    signal output_word, output_data : word_t;
    signal output_wr_level, output_rd_level : unsigned(C_OUT_FIFO_BITS downto 0);

    signal writer_start, writer_done, writer_truncated, writer_rejected, writer_request, writer_ready : std_logic;
    signal reader_start, reader_request, reader_ready, reader_data_valid, reader_error : std_logic;
    signal writer_base, reader_base, writer_address, reader_address : address_t;
    signal writer_burst : std_logic_vector(255 downto 0);
    signal reader_data : word_t;
    signal arb_busy, arb_error, slot_error : std_logic;

    signal stream_rst_n : std_logic;
    signal stream_start : std_logic := '0';
    signal stream_running : std_logic := '0';
    signal stream_rgb : std_logic_vector(23 downto 0);
    signal stream_ready, stream_valid, stream_first, stream_done, stream_error : std_logic;
    signal shown, underflow, padded_frame, skipped_any : std_logic := '0';
    signal offered_frames, skipped_frames, written_frames, shown_frames : unsigned(7 downto 0) :=
        (others => '0');

    attribute async_reg : string;
    attribute async_reg of capture_enable_meta, capture_enable_sync : signal is "true";
    attribute syn_keep : integer;
    attribute syn_keep of offered_frames, skipped_frames, written_frames, shown_frames : signal is 1;
begin
    -- Keep HDMI timing alive when the camera/memory session resets.
    stream_rst_n <= pixel_rst_n and replay_rst_n_i;
    source_enable_o <= capture_enable_sync;
    source_fault_o <= overflow or malformed or skipped_any;
    mem_fault_o <= reader_error or arb_error or slot_error or padded_frame;
    video_fault_o <= underflow or stream_error;
    offered_frames_o <= offered_frames;
    skipped_frames_o <= skipped_frames;
    written_frames_o <= written_frames;
    shown_frames_o <= shown_frames;

    process(source_clk, source_rst_n)
    begin
        if source_rst_n = '0' then
            capture_enable_meta <= '0';
            capture_enable_sync <= '0';
            offered_frames <= (others => '0');
            skipped_frames <= (others => '0');
            skipped_any <= '0';
        elsif rising_edge(source_clk) then
            capture_enable_meta <= capture_enabled;
            capture_enable_sync <= capture_enable_meta;
            if capture_start = '1' or capture_skipped = '1' then
                offered_frames <= offered_frames + 1;
            end if;
            if capture_skipped = '1' then
                skipped_frames <= skipped_frames + 1;
                skipped_any <= '1';
            end if;
        end if;
    end process;

    u_capture : entity work.gc0308_dvp_capture
        port map (
            pclk => source_clk, rst_n => source_rst_n, enable_i => capture_enable_sync,
            vsync_i => dvp_vsync_i, href_i => dvp_href_i, data_i => dvp_data_i,
            fifo_full_i => input_full, fifo_write_o => input_write, fifo_data_o => input_word,
            frame_start_o => capture_start, frame_end_o => capture_end, frame_bad_o => capture_bad,
            frame_skipped_o => capture_skipped, overflow_o => overflow, malformed_o => malformed
        );

    u_input_fifo : entity work.async_fifo_32
        generic map (G_ADDR_BITS => G_INPUT_FIFO_BITS)
        port map (
            wr_clk => source_clk, wr_rst_n => source_rst_n, wr_en_i => input_write,
            wr_data_i => input_word, wr_full_o => input_full, wr_level_o => open,
            rd_clk => mem_clk, rd_rst_n => mem_rst_n, rd_en_i => input_read,
            rd_data_o => input_data, rd_valid_o => input_valid, rd_empty_o => input_empty,
            rd_level_o => open
        );

    u_capture_start : entity work.pulse_toggle_cdc
        port map (source_clk, source_rst_n, capture_start, mem_clk, mem_rst_n, capture_start_mem);
    -- The last FIFO word is written before the end event. Its Gray pointer
    -- settles before this pulse, whose crossing is two destination edges longer.
    complete_camera_frames : if G_REQUIRE_COMPLETE generate
        good_end <= capture_end and not capture_bad;
        u_good_end : entity work.pulse_toggle_cdc
            port map (source_clk, source_rst_n, good_end, mem_clk, mem_rst_n, good_end_mem);
        u_bad_end : entity work.pulse_toggle_cdc
            port map (source_clk, source_rst_n, capture_bad, mem_clk, mem_rst_n, bad_end_mem);
        capture_end_mem <= good_end_mem or bad_end_mem;
    end generate;

    padded_test_frames : if not G_REQUIRE_COMPLETE generate
        u_capture_end : entity work.pulse_toggle_cdc
            port map (source_clk, source_rst_n, capture_end, mem_clk, mem_rst_n, capture_end_mem);
        bad_end_mem <= '0';
    end generate;
    u_replay_done : entity work.pulse_toggle_cdc
        port map (pixel_clk, stream_rst_n, stream_done, mem_clk, mem_rst_n, replay_done_mem);

    u_prepare : entity work.pulse_toggle_cdc
        port map (pixel_clk, stream_rst_n, prepare, mem_clk, mem_rst_n, prepare_mem);

    u_slots : entity work.frame_slot_controller
        port map (
            clk => mem_clk, rst_n => mem_rst_n, capture_start_i => capture_start_mem,
            writer_done_i => writer_done, writer_rejected_i => writer_rejected, replay_done_i => replay_done_mem, prepare_i => prepare_mem,
            capture_enable_o => capture_enabled, writer_start_o => writer_start,
            writer_base_o => writer_base, reader_start_o => reader_start,
            reader_base_o => reader_base, fault_o => slot_error
        );

    u_writer : entity work.hyperram_frame_writer
        generic map (G_REQUIRE_COMPLETE => G_REQUIRE_COMPLETE)
        port map (
            clk => mem_clk, rst_n => mem_rst_n, start_i => writer_start, base_i => writer_base,
            capture_end_i => capture_end_mem, capture_bad_i => bad_end_mem, fifo_empty_i => input_empty,
            fifo_data_i => input_data, fifo_valid_i => input_valid, fifo_read_o => input_read,
            request_o => writer_request, request_ready_i => writer_ready, address_o => writer_address,
            burst_o => writer_burst, arb_busy_i => arb_busy, frame_done_o => writer_done,
            truncated_o => writer_truncated, frame_rejected_o => writer_rejected
        );

    process(mem_clk, mem_rst_n)
    begin
        if mem_rst_n = '0' then
            written_frames <= (others => '0');
            padded_frame <= '0';
        elsif rising_edge(mem_clk) then
            if writer_done = '1' and writer_rejected = '0' then
                written_frames <= written_frames + 1;
            end if;
            if writer_truncated = '1' or writer_rejected = '1' then
                padded_frame <= '1';
            end if;
        end if;
    end process;

    u_reader : entity work.hyperram_frame_reader
        generic map (G_FIFO_ADDR_BITS => C_OUT_FIFO_BITS)
        port map (
            clk => mem_clk, rst_n => mem_rst_n, frame_start_i => reader_start,
            frame_base_addr_i => reader_base, rd_cmd_valid_o => reader_request,
            rd_cmd_ready_i => reader_ready, rd_cmd_addr_o => reader_address,
            rd_data_i => reader_data, rd_data_valid_i => reader_data_valid,
            fifo_wr_en_o => output_write, fifo_wr_data_o => output_word,
            fifo_wr_full_i => output_full, fifo_wr_level_i => output_wr_level,
            frame_read_done_o => open, error_o => reader_error, words_read_o => open
        );

    u_arbiter : entity work.hyperram_burst_arbiter
        port map (
            clk => mem_clk, rst_n => mem_rst_n,
            wr_req_i => writer_request, wr_ready_o => writer_ready,
            wr_addr_i => writer_address, wr_data_i => writer_burst,
            rd_req_i => reader_request, rd_ready_o => reader_ready, rd_addr_i => reader_address,
            rd_data_o => reader_data, rd_data_valid_o => reader_data_valid,
            mem_addr_o => mem_addr_o, mem_cmd_o => mem_cmd_o, mem_cmd_en_o => mem_cmd_en_o,
            mem_wr_data_o => mem_wr_data_o, mem_rd_data_i => mem_rd_data_i,
            mem_rd_data_valid_i => mem_rd_valid_i, busy_o => arb_busy, error_o => arb_error
        );

    u_output_fifo : entity work.async_fifo_32
        generic map (G_ADDR_BITS => C_OUT_FIFO_BITS)
        port map (
            wr_clk => mem_clk, wr_rst_n => mem_rst_n, wr_en_i => output_write,
            wr_data_i => output_word, wr_full_o => output_full, wr_level_o => output_wr_level,
            rd_clk => pixel_clk, rd_rst_n => stream_rst_n, rd_en_i => output_read,
            rd_data_o => output_data, rd_valid_o => output_valid, rd_empty_o => output_empty,
            rd_level_o => output_rd_level
        );

    process(pixel_clk, stream_rst_n)
    begin
        if stream_rst_n = '0' then
            stream_start <= '0';
            stream_running <= '0';
            shown_frames <= (others => '0');
        elsif rising_edge(pixel_clk) then
            stream_start <= '0';
            if stream_done = '1' then
                stream_running <= '0';
            elsif stream_running = '0' and output_rd_level >= C_PREFILL_WORDS then
                stream_start <= '1';
                stream_running <= '1';
            end if;
            if shown = '1' then
                shown_frames <= shown_frames + 1;
            end if;
        end if;
    end process;

    u_pixels : entity work.rgb565_fifo_stream
        port map (
            clk => pixel_clk, rst_n => stream_rst_n, frame_start_i => stream_start,
            fifo_empty_i => output_empty, fifo_rd_en_o => output_read,
            fifo_data_i => output_data, fifo_valid_i => output_valid,
            pixel_valid_o => stream_valid, pixel_ready_i => stream_ready,
            pixel_data_o => stream_rgb, pixel_sof_o => stream_first,
            frame_done_o => stream_done, error_o => stream_error
        );

    u_raster : entity work.hdmi_vga_raster
        generic map (G_BACKGROUND_RGB => G_BACKGROUND_RGB)
        port map (
            clk => pixel_clk, rst_n => pixel_rst_n, pixel_i => stream_rgb,
            pixel_valid_i => stream_valid, pixel_first_i => stream_first,
            pixel_ready_o => stream_ready, stream_end_i => stream_done, rgb_o => video_data_o,
            de_o => video_de_o, hs_o => video_hs_o, vs_o => video_vs_o,
            prepare_o => prepare, frame_shown_o => shown, underflow_o => underflow,
            stream_rst_n_i => stream_rst_n
        );
end architecture;
