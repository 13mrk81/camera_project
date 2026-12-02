library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.gc0308_profile.all;

-- Keep admission closed until SCCB writes, readback and measured cadence pass.
-- Reference-domain HREF/VSYNC are used only for slow timing measurements.
entity gc0308_config is
    generic (
        G_XCLK_HZ  : positive := 24_000_000;
        G_START_MS : positive := 10;
        G_TUNE_CADENCE : boolean := true
    );
    port (
        clk, rst_n           : in    std_logic;
        cam_vsync, cam_href   : in    std_logic;
        cam_scl, cam_sda     : inout std_logic;
        ready_o              : out   std_logic;
        fault_o              : out   std_logic;
        fault_code_o         : out   std_logic_vector(2 downto 0);
        frame_ticks_o        : out   unsigned(22 downto 0)
    );
end entity;

architecture rtl of gc0308_config is
    constant C_PERIOD : positive := G_XCLK_HZ / 30;
    constant C_MARGIN : positive := C_PERIOD / 300;  -- +/- 0.333%
    constant C_PILOT_ROW : positive := 800;
    constant C_ROW_OVERHEAD : positive := 648 + 42 + 4;
    constant C_WINDOW_HEIGHT : positive := 488;
    constant C_PILOT_VBLANK : positive := 12;
    constant C_SAMPLE_LINES : positive := 8;
    constant C_ROW_TARGET : positive := C_PERIOD / (C_WINDOW_HEIGHT + C_PILOT_VBLANK);
    constant C_ROW_BUDGET : natural := C_ROW_TARGET * C_SAMPLE_LINES * C_PILOT_ROW;
    constant C_FRAME_BUDGET : natural := C_PERIOD * C_SAMPLE_LINES;
    constant C_WATCHDOG : positive := G_XCLK_HZ / 5; -- bus or timing state timeout
    constant C_TURN_ON : positive := (G_XCLK_HZ / 1000) * G_START_MS;

    type state_t is (POWER_WAIT, PROBE, RESET_WAIT, INIT_WRITES, VERIFY_MODE,
                     WAIT_PREVIEW, FIND_LINE, MEASURE_LINES, DIVIDE_BUDGET,
                     WRITE_TIMING, VERIFY_TIMING, CHECK_SETTLE, CHECK_PERIOD,
                     RUNNING, RETRY_WAIT, FAILED);
    type adjustment_t is (HORIZONTAL, VERTICAL);
    signal state : state_t := POWER_WAIT;
    signal adjustment : adjustment_t := HORIZONTAL;
    signal stage_timer : natural range 0 to C_WATCHDOG := 0;
    signal index : natural range 0 to C_INIT_TABLE'length := 0;
    signal retries : natural range 0 to 2 := 0;

    signal sync_v, sync_h : std_logic_vector(2 downto 0) := (others => '0');
    signal vs_rise, vs_fall, hs_rise : std_logic;
    signal rows_counted : natural range 0 to C_SAMPLE_LINES - 1 := 0;
    signal stable_frames : natural range 0 to 2 := 0;
    signal line_ticks : natural range 0 to C_PERIOD := 0;
    signal divisor : natural range 0 to C_PERIOD := 0;
    signal budget : natural range 0 to C_ROW_BUDGET + C_PERIOD := 0;
    signal quotient : natural range 0 to 4608 := 0;
    signal hblank : unsigned(11 downto 0) := to_unsigned(106, 12);
    signal vblank : unsigned(11 downto 0) := to_unsigned(C_PILOT_VBLANK, 12);
    signal ticks : natural range 0 to C_WATCHDOG := 0;
    signal last_ticks : unsigned(22 downto 0) := (others => '0');
    signal fault_code : std_logic_vector(2 downto 0) := "000";

    signal bus_start, bus_read, bus_busy, bus_done, bus_nack : std_logic := '0';
    signal bus_in_flight, bus_state : std_logic := '0';
    signal bus_address, bus_write, bus_value, bus_expected : byte_t;
    signal ack_count : std_logic_vector(1 downto 0);
    attribute async_reg : string;
    attribute async_reg of sync_h, sync_v : signal is "true";
begin
    ready_o <= '1' when state = RUNNING else '0';
    fault_o <= '1' when state = FAILED or (state = RUNNING and fault_code /= "000") else '0';
    fault_code_o <= fault_code;
    frame_ticks_o <= last_ticks;
    vs_rise <= sync_v(1) and not sync_v(2);
    vs_fall <= sync_v(2) and not sync_v(1);
    hs_rise <= sync_h(1) and not sync_h(2);

    u_sccb : entity work.i2c_master_nack
        generic map (G_CLK_FREQ_HZ => G_XCLK_HZ, G_I2C_FREQ_HZ => 100_000)
        port map (
            clk => clk, rst_n => rst_n, start => bus_start, rw => bus_read,
            dev_addr => "0100001", reg_addr => bus_address, wr_data => bus_write,
            rd_data => bus_value, ack_out => open, nack_seen => bus_nack,
            ack_count => ack_count, busy => bus_busy, done => bus_done,
            dbg_rx => open, dbg_shift => open, dbg_phase => open, dbg_seq => open,
            dbg_state => open, dbg_sda_in => open, dbg_scl_low => open,
            dbg_sda_low => open, scl => cam_scl, sda => cam_sda
        );

    process(state, index, hblank, vblank)
        variable timing_value : byte_t;
    begin
        timing_value := x"00";
        bus_state <= '1';
        bus_read <= '0';
        bus_address <= x"FE";
        bus_write <= x"00";
        bus_expected <= x"00";

        case state is
            when PROBE =>
                case index is
                    when 0 => null; -- select page 0
                    when 1 =>
                        bus_address <= x"00"; bus_read <= '1'; bus_expected <= x"9B";
                    when others => bus_write <= x"80"; -- soft reset
                end case;
            when INIT_WRITES =>
                bus_address <= C_INIT_TABLE(index).addr;
                bus_write <= C_INIT_TABLE(index).data;
                -- Override the page-zero timing values for the fixed profile.
                if not G_TUNE_CADENCE then
                    if C_INIT_TABLE(index).addr = x"01" and C_INIT_TABLE(index).data = x"6A" then
                        bus_write <= x"8A";
                    elsif C_INIT_TABLE(index).addr = x"0F" and C_INIT_TABLE(index).data = x"00" then
                        bus_write <= x"03";
                    end if;
                end if;
            when VERIFY_MODE =>
                bus_read <= '1';
                bus_address <= C_MODE_READBACK(index).addr;
                bus_expected <= C_MODE_READBACK(index).data;
                if not G_TUNE_CADENCE then
                    case C_MODE_READBACK(index).addr is
                        when x"01" => bus_expected <= x"8A";
                        when x"0F" => bus_expected <= x"03";
                        when others => null;
                    end case;
                end if;
            when WRITE_TIMING | VERIFY_TIMING =>
                case index is
                    when 0 =>
                        bus_address <= x"01";
                        timing_value := std_logic_vector(hblank(7 downto 0));
                    when 1 =>
                        bus_address <= x"02";
                        timing_value := std_logic_vector(vblank(7 downto 0));
                    when others =>
                        bus_address <= x"0F";
                        timing_value := std_logic_vector(vblank(11 downto 8) & hblank(11 downto 8));
                end case;
                bus_write <= timing_value;
                bus_expected <= timing_value;
                if state = VERIFY_TIMING then
                    bus_read <= '1';
                end if;
            when others =>
                bus_state <= '0';
        end case;
    end process;

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            state <= POWER_WAIT;
            adjustment <= HORIZONTAL;
            retries <= 0;
            stage_timer <= 0;
            index <= 0;
            sync_v <= (others => '0');
            sync_h <= (others => '0');
            rows_counted <= 0;
            stable_frames <= 0;
            line_ticks <= 0;
            divisor <= 0;
            budget <= 0;
            quotient <= 0;
            hblank <= to_unsigned(106, 12);
            vblank <= to_unsigned(C_PILOT_VBLANK, 12);
            ticks <= 0;
            last_ticks <= (others => '0');
            fault_code <= "000";
            bus_start <= '0';
            bus_in_flight <= '0';
        elsif rising_edge(clk) then
            sync_v <= sync_v(1 downto 0) & cam_vsync;
            sync_h <= sync_h(1 downto 0) & cam_href;
            bus_start <= '0';
            if stage_timer < C_WATCHDOG then
                stage_timer <= stage_timer + 1;
            end if;

            if state /= RUNNING and state /= FAILED and state /= RETRY_WAIT
               and stage_timer = C_WATCHDOG then
                if bus_state = '1' then fault_code <= "001";
                else fault_code <= "011"; end if;
                bus_in_flight <= '0';
                stage_timer <= 0;
                state <= RETRY_WAIT;
            elsif bus_state = '1' then
                if bus_in_flight = '0' and bus_busy = '0' then
                    bus_start <= '1';
                    bus_in_flight <= '1';
                elsif bus_done = '1' then
                    bus_in_flight <= '0';
                    stage_timer <= 0;
                    if bus_nack = '1' or ack_count /= "11" then
                        fault_code <= "001";
                        state <= RETRY_WAIT;
                    elsif bus_read = '1' and bus_value /= bus_expected then
                        fault_code <= "010";
                        state <= RETRY_WAIT;
                    else
                        index <= index + 1;
                        case state is
                            when PROBE =>
                                if index = 2 then index <= 0; state <= RESET_WAIT; end if;
                            when INIT_WRITES =>
                                if index = C_INIT_TABLE'length - 1 then
                                    index <= 0; state <= VERIFY_MODE;
                                end if;
                            when VERIFY_MODE =>
                                if index = C_MODE_READBACK'length - 1 then
                                    index <= 0;
                                    stable_frames <= 0;
                                    if G_TUNE_CADENCE then
                                        state <= WAIT_PREVIEW;
                                    else
                                        fault_code <= "000";
                                        ticks <= 0;
                                        state <= RUNNING;
                                    end if;
                                end if;
                            when WRITE_TIMING =>
                                if index = 2 then index <= 0; state <= VERIFY_TIMING; end if;
                            when VERIFY_TIMING =>
                                if index = 2 then
                                    index <= 0;
                                    stable_frames <= 0;
                                    if adjustment = HORIZONTAL then
                                        adjustment <= VERTICAL;
                                        state <= WAIT_PREVIEW;
                                    else
                                        state <= CHECK_SETTLE;
                                    end if;
                                end if;
                            when others => null;
                        end case;
                    end if;
                end if;
            else
                case state is
                    when POWER_WAIT | RESET_WAIT =>
                        if stage_timer = C_TURN_ON - 1 then
                            stage_timer <= 0;
                            if state = POWER_WAIT then state <= PROBE;
                            else state <= INIT_WRITES; end if;
                        end if;
                    when WAIT_PREVIEW | CHECK_SETTLE =>
                        -- Ignore the initial boundary and the first frame after a mode write.
                        if vs_rise = '1' and stable_frames < 2 then
                            stable_frames <= stable_frames + 1;
                        elsif vs_rise = '1' then
                            stage_timer <= 0;
                            stable_frames <= 0;
                            ticks <= 0;
                            if state = WAIT_PREVIEW then state <= FIND_LINE;
                            else state <= CHECK_PERIOD; end if;
                        end if;
                    when FIND_LINE =>
                        if hs_rise = '1' and sync_v(1) = '1' then
                            line_ticks <= 0;
                            rows_counted <= 0;
                            state <= MEASURE_LINES;
                        end if;
                    when MEASURE_LINES =>
                        if vs_fall = '1' or line_ticks = C_PERIOD then
                            state <= FIND_LINE;
                        elsif hs_rise = '1' and rows_counted = C_SAMPLE_LINES - 1 then
                            divisor <= line_ticks + 1;
                            quotient <= 0;
                            if adjustment = HORIZONTAL then
                                -- Floor measured horizontal units, then re-measure.
                                budget <= C_ROW_BUDGET;
                            else
                                -- Round the desired number of rows to the nearest integer.
                                budget <= C_FRAME_BUDGET + (line_ticks + 1) / 2;
                            end if;
                            state <= DIVIDE_BUDGET;
                        else
                            line_ticks <= line_ticks + 1;
                            if hs_rise = '1' then rows_counted <= rows_counted + 1; end if;
                        end if;
                    when DIVIDE_BUDGET =>
                        -- A small sequential divide runs only during initialization.
                        if budget >= divisor and quotient < 4608 then
                            budget <= budget - divisor;
                            quotient <= quotient + 1;
                        else
                            if adjustment = HORIZONTAL and
                               quotient >= C_ROW_OVERHEAD + 33 and quotient < C_ROW_OVERHEAD + 4096 then
                                hblank <= to_unsigned(quotient - C_ROW_OVERHEAD, 12);
                                index <= 0; stage_timer <= 0; state <= WRITE_TIMING;
                            elsif adjustment = VERTICAL and
                                  quotient >= C_WINDOW_HEIGHT + 5 and quotient < C_WINDOW_HEIGHT + 4096 then
                                vblank <= to_unsigned(quotient - C_WINDOW_HEIGHT, 12);
                                index <= 0; stage_timer <= 0; state <= WRITE_TIMING;
                            else
                                fault_code <= "100"; stage_timer <= 0; state <= RETRY_WAIT;
                            end if;
                        end if;
                    when CHECK_PERIOD | RUNNING =>
                        if vs_rise = '1' then
                            last_ticks <= to_unsigned(ticks + 1, last_ticks'length);
                            ticks <= 0;
                            if ticks + 1 >= C_PERIOD - C_MARGIN and ticks + 1 <= C_PERIOD + C_MARGIN then
                                if state = CHECK_PERIOD then
                                    stage_timer <= 0;
                                    if stable_frames = 2 then
                                        fault_code <= "000";
                                        state <= RUNNING;
                                    else
                                        stable_frames <= stable_frames + 1;
                                    end if;
                                end if;
                            elsif state = CHECK_PERIOD then
                                fault_code <= "100"; stage_timer <= 0; state <= RETRY_WAIT;
                            elsif G_TUNE_CADENCE then
                                fault_code <= "100";
                            end if;
                        elsif ticks < C_WATCHDOG then
                            ticks <= ticks + 1;
                        elsif state = RUNNING then
                            fault_code <= "011";
                        end if;
                    when RETRY_WAIT =>
                        if stage_timer = C_TURN_ON - 1 then
                            stage_timer <= 0;
                            if retries = 2 then
                                state <= FAILED;
                            else
                                retries <= retries + 1;
                                index <= 0;
                                adjustment <= HORIZONTAL;
                                hblank <= to_unsigned(106, 12);
                                vblank <= to_unsigned(C_PILOT_VBLANK, 12);
                                state <= PROBE;
                            end if;
                        end if;
                    when FAILED => null;
                    when others => null;
                end case;
            end if;
        end if;
    end process;
end architecture;
