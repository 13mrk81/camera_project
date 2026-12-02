library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_synthetic_camera_hdmi is
    generic (
        G_START_DELAY_US : positive := 80;
        G_RUN_FRAMES  : positive := 12;
        G_READ_DELAY  : natural := 9;
        G_FAST_DVP : boolean := false;
        G_LIVE_MODE : boolean := false;
        G_VERIFY_RESTART : boolean := false
    );
end entity;

architecture test of tb_synthetic_camera_hdmi is
    constant G_START_DELAY : time := G_START_DELAY_US * 1 us;
    constant C_WIDTH : positive := 640;
    constant C_HEIGHT : positive := 480;
    constant C_WORDS : positive := C_WIDTH * C_HEIGHT / 2;
    constant C_BURSTS : positive := C_WORDS / 8;
    constant C_SLOTS : positive := 4;
    function dvp_scale return positive is
    begin
        if G_FAST_DVP then return 2; else return 1; end if;
    end function;

    function fifo_address_bits return positive is
    begin
        if G_LIVE_MODE then return 11; else return 10; end if;
    end function;

    function background_rgb return std_logic_vector is
    begin
        if G_LIVE_MODE then return x"00FF00"; else return x"000000"; end if;
    end function;

    constant C_BACKGROUND : std_logic_vector(23 downto 0) := background_rgb;
    constant C_FRAME_PERIOD : positive := 800000 * dvp_scale;
    constant C_HALF_DVP_PERIOD : time := 20832 ps / dvp_scale;
    constant C_LINE_CLOCKS : positive := 1600 * dvp_scale;

    signal running : boolean := true;
    signal source_clk, mem_clk, pix_clk : std_logic := '0';
    signal source_rst_n, memory_rst_n, pixel_rst_n, source_run : std_logic := '0';
    signal initial_memory_rst_n, initial_source_rst_n : std_logic := '0';
    signal session_n : std_logic := '1';
    signal replay_rst_n, restart_requested : std_logic := '0';
    signal vsync, href, new_pattern, enable : std_logic;
    signal dvp_byte : std_logic_vector(7 downto 0);
    signal address : std_logic_vector(21 downto 0);
    signal cmd, cmd_en, rd_valid, de, hs, vs : std_logic := '0';
    signal wr_word, rd_word : std_logic_vector(31 downto 0) := (others => '0');
    signal video : std_logic_vector(23 downto 0);
    signal offered, skipped, written, shown : unsigned(7 downto 0);
    signal source_fault, mem_fault, video_fault : std_logic;
    signal symbol_red, symbol_green, symbol_blue : std_logic_vector(9 downto 0);
    signal tmds_control : std_logic_vector(1 downto 0);

    subtype pixel_t is std_logic_vector(15 downto 0);
    subtype pixel888_t is std_logic_vector(23 downto 0);
    subtype channel_t is std_logic_vector(7 downto 0);
    subtype symbol_t is std_logic_vector(9 downto 0);
    type colors_t is array (0 to 7) of pixel_t;
    constant C_COLORS : colors_t :=
        (x"FFFF", x"FFE0", x"07FF", x"07E0", x"F81F", x"F800", x"001F", x"0000");
    type controls_t is array (0 to 3) of symbol_t;
    constant C_CONTROL : controls_t :=
        ("1101010100", "0010101011", "0101010100", "1010101011");

    function expected_pixel(frame, x, y : natural) return pixel_t is
    begin
        if x >= 632 then
            return std_logic_vector(to_unsigned(16#8000# + y * 8 + x mod 8, 16));
        elsif x / 8 = frame mod 80 then
            return not C_COLORS(x / 80);
        else
            return C_COLORS(x / 80);
        end if;
    end function;

    function expand(pixel : pixel_t) return pixel888_t is
    begin
        return pixel(15 downto 11) & pixel(15 downto 13) &
               pixel(10 downto 5) & pixel(10 downto 9) &
               pixel(4 downto 0) & pixel(4 downto 2);
    end function;

    function decode_symbol(symbol : symbol_t) return channel_t is
        variable expanded, result : channel_t;
    begin
        expanded := symbol(7 downto 0);
        if symbol(9) = '1' then
            expanded := not expanded;
        end if;
        result(0) := expanded(0);
        for bit_index in 1 to 7 loop
            result(bit_index) := (expanded(bit_index) xor expanded(bit_index - 1)) xor not symbol(8);
        end loop;
        return result;
    end function;
begin
    assert not G_VERIFY_RESTART or G_LIVE_MODE severity failure;
    -- Exact 24:48:25.2 frequency ratios at picosecond precision. Start the
    -- domains at unrelated phases to exercise the CDCs.
    source_clk <= not source_clk after C_HALF_DVP_PERIOD when running else '0';
    mem_clk <= not mem_clk after 10416 ps when running else '0';
    pix_clk <= not pix_clk after 19840 ps when running else '0';
    pixel_rst_n <= '1' after 235 ns;
    initial_memory_rst_n <= '1' after G_START_DELAY;
    initial_source_rst_n <= '1' after G_START_DELAY + 123 ns;
    memory_rst_n <= initial_memory_rst_n and session_n;
    source_rst_n <= initial_source_rst_n and session_n;
    replay_rst_n <= memory_rst_n when G_LIVE_MODE else '1';

    process(source_clk, source_rst_n)
    begin
        if source_rst_n = '0' then
            source_run <= '0';
        elsif rising_edge(source_clk) then
            source_run <= source_run or enable;
        end if;
    end process;

    restart_session : if G_VERIFY_RESTART generate
        process
        begin
            wait until restart_requested = '1';
            session_n <= '0';
            wait for 3 ms;
            session_n <= '1';
            wait;
        end process;
    end generate;

    u_pattern : entity work.gc0308_test_pattern
        generic map (G_LINE_CLOCKS => C_LINE_CLOCKS)
        port map (source_clk, source_run, vsync, href, dvp_byte, new_pattern);
    u_pipeline : entity work.camera_hdmi_pipeline
        generic map (G_INPUT_FIFO_BITS => fifo_address_bits, G_REQUIRE_COMPLETE => G_LIVE_MODE,
                     G_BACKGROUND_RGB => C_BACKGROUND)
        port map (
            source_clk, mem_clk, pix_clk, source_rst_n, memory_rst_n, pixel_rst_n,
            vsync, href, dvp_byte, enable, address, cmd, cmd_en, wr_word, rd_word, rd_valid,
            video, de, hs, vs, offered, skipped, written, shown, source_fault, mem_fault, video_fault,
            replay_rst_n
        );
    tmds_control <= vs & hs;
    u_blue : entity work.svo_tmds
        port map (pix_clk, pixel_rst_n, de, tmds_control, video(7 downto 0), symbol_blue);
    u_green : entity work.svo_tmds
        port map (pix_clk, pixel_rst_n, de, "00", video(15 downto 8), symbol_green);
    u_red : entity work.svo_tmds
        port map (pix_clk, pixel_rst_n, de, "00", video(23 downto 16), symbol_red);

    process(source_clk)
        variable first : boolean := true;
        variable elapsed : natural := 0;
    begin
        if rising_edge(source_clk) then
            assert href /= '1' or vsync = '1' report "HREF outside VSYNC" severity failure;
            if source_rst_n = '0' then
                first := true;
            elsif new_pattern = '1' then
                if not first then
                    assert elapsed = C_FRAME_PERIOD report "Source frame rate is not 30 Hz"
                        severity failure;
                end if;
                elapsed := 0;
                first := false;
            end if;
            elapsed := elapsed + 1;
        end if;
    end process;

    -- User-port behavioral model for IPUG944 BL32. Sample the first write word
    -- with the command and return reads with variable latency and beat gaps.
    process(mem_clk, memory_rst_n)
        type memory_t is array (0 to C_WORDS * C_SLOTS - 1) of std_logic_vector(31 downto 0);
        type ids_t is array (0 to C_SLOTS - 1) of integer;
        variable memory : memory_t;
        variable committed : ids_t := (others => -1);
        variable cycle, last_command, command_count : natural := 0;
        variable read_left, write_left, pending_delay : natural := 0;
        variable write_frame, write_burst, read_burst : natural := 0;
        variable next_word, word_offset, word_x, word_y, slot : natural := 0;
        variable current_display_slot : natural := 0;
        variable insert_gap : boolean := false;
        variable wanted : std_logic_vector(31 downto 0);
    begin
        if memory_rst_n = '0' then
            rd_valid <= '0';
            committed := (others => -1);
            cycle := 0;
            last_command := 0;
            command_count := 0;
            read_left := 0;
            write_left := 0;
            pending_delay := 0;
            write_frame := 0;
            write_burst := 0;
            read_burst := 0;
        elsif rising_edge(mem_clk) then
            cycle := cycle + 1;
            rd_valid <= '0';
            assert source_fault = '0' and mem_fault = '0'
                report "Capture or memory fault" severity failure;

            if cmd_en = '1' then
                assert read_left = 0 and write_left = 0 report "Overlapping bursts" severity failure;
                assert last_command = 0 or cycle - last_command >= 21
                    report "Command cooldown violation" severity failure;
                last_command := cycle;
                command_count := command_count + 1;
                next_word := to_integer(unsigned(address)) / 2;
                assert next_word < C_WORDS * C_SLOTS and address(3 downto 0) = "0000"
                    report "Command outside the aligned frame-slot map" severity failure;
                slot := next_word / C_WORDS;
                if cmd = '1' then
                    assert slot = write_frame mod C_SLOTS and next_word mod C_WORDS = write_burst * 8
                        report "Write address out of sequence" severity failure;
                    if write_burst = 0 then
                        committed(slot) := -1;
                    end if;
                    write_left := 8;
                else
                    assert committed(slot) /= -1 report "Read of uncommitted slot" severity failure;
                    assert next_word mod C_WORDS = read_burst * 8
                        report "Read address out of sequence" severity failure;
                    if read_burst = 0 then
                        current_display_slot := slot;
                    end if;
                    assert slot = current_display_slot report "Slot changed mid-frame" severity failure;
                    read_burst := (read_burst + 1) mod C_BURSTS;
                    read_left := 8;
                    pending_delay := G_READ_DELAY + command_count mod 5;
                    insert_gap := command_count mod 11 = 0;
                end if;
            end if;

            if write_left > 0 then
                word_offset := next_word mod C_WORDS;
                word_x := 2 * (word_offset mod (C_WIDTH / 2));
                word_y := word_offset / (C_WIDTH / 2);
                wanted := expected_pixel(write_frame, word_x, word_y) &
                          expected_pixel(write_frame, word_x + 1, word_y);
                assert wr_word = wanted report "Wrong RGB565 word or pixel order" severity failure;
                memory(next_word) := wr_word;
                write_left := write_left - 1;
                next_word := next_word + 1;
                if write_left = 0 then
                    if write_burst = C_BURSTS - 1 then
                        committed(slot) := write_frame;
                        write_frame := write_frame + 1;
                        write_burst := 0;
                    else
                        write_burst := write_burst + 1;
                    end if;
                end if;
            elsif pending_delay > 0 then
                pending_delay := pending_delay - 1;
            elsif read_left = 4 and insert_gap then
                insert_gap := false;
            elsif read_left > 0 then
                rd_word <= memory(next_word);
                rd_valid <= '1';
                read_left := read_left - 1;
                next_word := next_word + 1;
            end if;
        end if;
    end process;

    process(pix_clk)
        type video_history_t is array (0 to 2) of pixel888_t;
        type control_history_t is array (0 to 2) of natural range 0 to 3;
        variable previous_video : video_history_t := (others => (others => '0'));
        variable previous_control : control_history_t := (others => 0);
        variable previous_de : std_logic_vector(0 to 2) := (others => '0');
        variable x, y, replay_count, startup_checks : natural := 0;
        variable real_frame : boolean := false;
        variable control : natural range 0 to 3;
        variable wanted : pixel888_t;
    begin
        if rising_edge(pix_clk) and pixel_rst_n = '1' then
            assert video_fault = '0' report "Video underflow or stream fault" severity failure;
            assert (de = '1') = (x < 640 and y < 480) report "DE timing" severity failure;
            assert (hs = '0') = (x >= 656 and x < 752) report "HS timing" severity failure;
            assert (vs = '0') = (y >= 490 and y < 492) report "VS timing" severity failure;

            if replay_rst_n = '0' then
                real_frame := false;
                replay_count := 0;
            elsif y = 0 and de = '1' and not real_frame and video /= C_BACKGROUND then
                if G_LIVE_MODE then
                    assert x = 0 report "Camera picture did not start at the raster boundary"
                        severity failure;
                end if;
                real_frame := true;
            end if;
            if G_VERIFY_RESTART and restart_requested = '0' and real_frame and
               x = 127 and y = 4 then
                restart_requested <= '1';
                report "Restarting the camera/memory session during active video";
            end if;
            if real_frame and de = '1' then
                wanted := expand(expected_pixel(replay_count / 2, x, y));
                assert video = wanted
                    report "Wrong HDMI RGB or frame cadence at replay " & integer'image(replay_count) &
                           ", x=" & integer'image(x) & ", y=" & integer'image(y)
                    severity failure;
            elsif de = '1' then
                assert video = C_BACKGROUND report "Wrong background or a partial frame"
                    severity failure;
            else
                assert video = x"000000" report "Pixel data leaked into blanking" severity failure;
            end if;

            if startup_checks >= 3 then
                if previous_de(2) = '1' then
                    assert (decode_symbol(symbol_red) & decode_symbol(symbol_green) &
                            decode_symbol(symbol_blue)) = previous_video(2)
                        report "TMDS RGB decode mismatch" severity failure;
                else
                    assert symbol_blue = C_CONTROL(previous_control(2)) and
                           symbol_green = C_CONTROL(0) and symbol_red = C_CONTROL(0)
                        report "TMDS lane/control mismatch" severity failure;
                end if;
            else
                startup_checks := startup_checks + 1;
            end if;
            control := to_integer(unsigned(tmds_control));
            previous_video := (video, previous_video(0), previous_video(1));
            previous_control := (control, previous_control(0), previous_control(1));
            previous_de := de & previous_de(0 to 1);

            if x = 799 then
                x := 0;
                if y = 524 then
                    y := 0;
                    if real_frame then
                        replay_count := replay_count + 1;
                        if replay_count mod 2 = 0 then
                            report "Checked source frame " & integer'image(replay_count / 2) &
                                   " through two HDMI scans";
                        end if;
                        if replay_count = G_RUN_FRAMES then
                            assert not G_VERIFY_RESTART or restart_requested = '1'
                                report "Restart was not exercised" severity failure;
                            assert shown = G_RUN_FRAMES and skipped = 0 and
                                   offered >= written and offered <= written + 1 and
                                   written >= G_RUN_FRAMES / 2
                                report "Status counters do not match complete frames" severity failure;
                            report "PASS: " & integer'image(replay_count) &
                                   " full rasters, two per source frame, TMDS decoded and no faults";
                            running <= false;
                        end if;
                    end if;
                else
                    y := y + 1;
                end if;
            else
                x := x + 1;
            end if;
        end if;
    end process;

    process
    begin
        wait for G_START_DELAY + (G_RUN_FRAMES + 9) * 17 ms;
        assert not running report "Timeout waiting for complete displayed frames" severity failure;
        wait;
    end process;
end architecture;
