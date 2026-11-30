library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Simulation-only test for SVO raster timing + three parallel TMDS encoders.
-- This test deliberately bypasses HyperRAM, PLLs, OSER10 and LVDS primitives.
entity tb_svo_hdmi_pipeline is
end entity;

architecture sim of tb_svo_hdmi_pipeline is
    constant C_CLK_PERIOD       : time := 41.666667 ns; -- 24 MHz
    constant C_ACTIVE_WIDTH     : positive := 640;
    constant C_ACTIVE_HEIGHT    : positive := 480;
    constant C_H_TOTAL          : positive := 800;
    constant C_V_TOTAL          : positive := 500;
    constant C_FRAME_PIXELS     : positive := C_ACTIVE_WIDTH * C_ACTIVE_HEIGHT;
    constant C_FRAME_TOKENS     : positive := C_H_TOTAL * C_V_TOTAL;

    signal clk       : std_logic := '0';
    signal resetn    : std_logic := '0';

    signal in_valid  : std_logic := '1';
    signal in_ready  : std_logic;
    signal in_data   : std_logic_vector(23 downto 0);
    signal in_user   : std_logic_vector(0 downto 0);
    signal source_index : natural range 0 to C_FRAME_PIXELS - 1 := 0;

    signal out_valid : std_logic;
    signal out_data  : std_logic_vector(23 downto 0);
    signal out_user  : std_logic_vector(3 downto 0);

    signal de         : std_logic;
    signal blue_ctrl  : std_logic_vector(1 downto 0);
    signal tmds_red   : std_logic_vector(9 downto 0);
    signal tmds_green : std_logic_vector(9 downto 0);
    signal tmds_blue  : std_logic_vector(9 downto 0);

    function has_unknown(v : std_logic_vector) return boolean is
    begin
        for i in v'range loop
            if v(i) /= '0' and v(i) /= '1' then
                return true;
            end if;
        end loop;
        return false;
    end function;
begin
    clk <= not clk after C_CLK_PERIOD / 2;

    process
    begin
        resetn <= '0';
        wait for 200 ns;
        resetn <= '1';
        wait;
    end process;

    -- Infinite deterministic RGB stream. SOF is attached to pixel zero of
    -- every source frame and the counter advances only on ready/valid.
    in_data <= std_logic_vector(to_unsigned(source_index, in_data'length));
    in_user(0) <= '1' when source_index = 0 else '0';

    process(clk)
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                source_index <= 0;
            elsif in_valid = '1' and in_ready = '1' then
                if source_index = C_FRAME_PIXELS - 1 then
                    source_index <= 0;
                else
                    source_index <= source_index + 1;
                end if;
            end if;
        end if;
    end process;

    u_svo : entity work.svo_enc
        generic map (
            G_BITS_PER_PIXEL => 24,
            G_XY_BITS        => 14,
            G_HOR_PIXELS     => C_ACTIVE_WIDTH,
            G_VER_PIXELS     => C_ACTIVE_HEIGHT
        )
        port map (
            clk             => clk,
            resetn          => resetn,
            in_axis_tvalid  => in_valid,
            in_axis_tready  => in_ready,
            in_axis_tdata   => in_data,
            in_axis_tuser   => in_user,
            out_axis_tvalid => out_valid,
            out_axis_tready => '1',
            out_axis_tdata  => out_data,
            out_axis_tuser  => out_user
        );

    de        <= out_valid and not out_user(3);
    blue_ctrl <= out_user(2 downto 1);

    u_tmds_red : entity work.svo_tmds
        port map (
            clk => clk, resetn => resetn, de => de, ctrl => "00",
            din => out_data(23 downto 16), dout => tmds_red
        );

    u_tmds_green : entity work.svo_tmds
        port map (
            clk => clk, resetn => resetn, de => de, ctrl => "00",
            din => out_data(15 downto 8), dout => tmds_green
        );

    u_tmds_blue : entity work.svo_tmds
        port map (
            clk => clk, resetn => resetn, de => de, ctrl => blue_ctrl,
            din => out_data(7 downto 0), dout => tmds_blue
        );

    -- Once the TMDS encoder pipeline has flushed reset values, its outputs
    -- must remain fully binary (no U/X propagation).
    process(clk)
        variable settled_cycles : natural := 0;
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                settled_cycles := 0;
            elsif settled_cycles < 4 then
                settled_cycles := settled_cycles + 1;
            else
                assert not has_unknown(tmds_red)
                    report "TMDS red contains an unknown value" severity failure;
                assert not has_unknown(tmds_green)
                    report "TMDS green contains an unknown value" severity failure;
                assert not has_unknown(tmds_blue)
                    report "TMDS blue contains an unknown value" severity failure;
            end if;
        end if;
    end process;

    -- Measure one complete output raster from SOF to the next SOF.
    process
        variable frame_tokens : natural := 0;
        variable active_tokens : natural := 0;
        variable hsync_tokens : natural := 0;
        variable vsync_tokens : natural := 0;
        variable found_sof : boolean := false;
    begin
        wait until resetn = '1';

        while not found_sof loop
            wait until rising_edge(clk);
            if out_valid = '1' and out_user(0) = '1' then
                found_sof := true;
            end if;
        end loop;

        -- The first SOF token is coordinate (0,0) and is blanked.
        frame_tokens := 1;

        loop
            wait until rising_edge(clk);
            if out_valid = '1' then
                if out_user(0) = '1' then
                    exit;
                end if;

                frame_tokens := frame_tokens + 1;

                if out_user(3) = '0' then
                    active_tokens := active_tokens + 1;
                end if;
                if out_user(1) = '1' then
                    hsync_tokens := hsync_tokens + 1;
                end if;
                if out_user(2) = '1' then
                    vsync_tokens := vsync_tokens + 1;
                end if;
            end if;
        end loop;

        assert frame_tokens = C_FRAME_TOKENS
            report "Raster token count mismatch: " & natural'image(frame_tokens)
            severity failure;
        assert active_tokens = C_FRAME_PIXELS
            report "Active pixel count mismatch: " & natural'image(active_tokens)
            severity failure;
        assert hsync_tokens = 56 * C_V_TOTAL
            report "HSYNC token count mismatch: " & natural'image(hsync_tokens)
            severity failure;
        assert vsync_tokens = 4 * C_H_TOTAL
            report "VSYNC token count mismatch: " & natural'image(vsync_tokens)
            severity failure;

        report "PASS: SVO raster and three parallel TMDS encoders. " &
               "tokens=" & natural'image(frame_tokens) &
               ", active=" & natural'image(active_tokens) &
               ", hsync=" & natural'image(hsync_tokens) &
               ", vsync=" & natural'image(vsync_tokens)
            severity note;
        wait;
    end process;
end architecture;
