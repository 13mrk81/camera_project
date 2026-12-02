library ieee;
use ieee.std_logic_1164.all;

-- VGA/DVI timing for a 25.2 MHz pixel clock. The raster runs during memory
-- initialization and recovery, so pixel starvation cannot disturb HDMI sync.
entity hdmi_vga_raster is
    generic (
        G_BACKGROUND_RGB : std_logic_vector(23 downto 0) := x"000000"
    );
    port (
        clk, rst_n       : in  std_logic;
        pixel_i          : in  std_logic_vector(23 downto 0);
        pixel_valid_i    : in  std_logic;
        pixel_first_i    : in  std_logic;
        pixel_ready_o    : out std_logic;
        stream_end_i     : in  std_logic;
        rgb_o            : out std_logic_vector(23 downto 0);
        de_o, hs_o, vs_o  : out std_logic;
        prepare_o        : out std_logic;
        frame_shown_o    : out std_logic;
        underflow_o      : out std_logic;
        stream_rst_n_i   : in  std_logic := '1'
    );
end entity;

architecture rtl of hdmi_vga_raster is
    constant C_WIDTH   : positive := 640;
    constant C_HEIGHT  : positive := 480;
    constant C_H_TOTAL : positive := 800;
    constant C_V_TOTAL : positive := 525;
    signal x : natural range 0 to C_H_TOTAL - 1 := 0;
    signal y : natural range 0 to C_V_TOTAL - 1 := 0;
    signal show_frame, discard_frame : std_logic := '0';
    signal active, last_active, last_blank : std_logic;
begin
    active <= '1' when x < C_WIDTH and y < C_HEIGHT else '0';
    last_active <= '1' when x = C_WIDTH - 1 and y = C_HEIGHT - 1 else '0';
    last_blank <= '1' when x = C_H_TOTAL - 1 and y = C_V_TOTAL - 1 else '0';
    -- Select the next slot late in vertical blanking, with eleven full
    -- lines left to prefetch. Use the same selection phase at startup.
    prepare_o <= '1' when x = 0 and y = C_V_TOTAL - 11 else '0';
    de_o <= active;
    hs_o <= '0' when x >= 656 and x < 752 else '1';
    vs_o <= '0' when y >= 490 and y < 492 else '1';
    rgb_o <= pixel_i when active = '1' and stream_rst_n_i = '1'
                 and show_frame = '1' and pixel_valid_i = '1'
             else G_BACKGROUND_RGB when active = '1'
             else (others => '0');
    pixel_ready_o <= stream_rst_n_i and ((active and show_frame) or discard_frame);

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            x <= 0;
            y <= 0;
            show_frame <= '0';
            discard_frame <= '0';
            frame_shown_o <= '0';
            underflow_o <= '0';
        elsif rising_edge(clk) then
            frame_shown_o <= '0';
            if x = C_H_TOTAL - 1 then
                x <= 0;
                if y = C_V_TOTAL - 1 then
                    y <= 0;
                else
                    y <= y + 1;
                end if;
            else
                x <= x + 1;
            end if;

            if stream_rst_n_i = '0' then
                show_frame <= '0';
                discard_frame <= '0';
                underflow_o <= '0';
            elsif last_blank = '1' then
                show_frame <= pixel_valid_i and pixel_first_i and not discard_frame;
            elsif active = '1' and show_frame = '1' then
                if pixel_valid_i = '0' then
                    underflow_o <= '1';
                    show_frame <= '0';
                    discard_frame <= '1';
                elsif last_active = '1' then
                    frame_shown_o <= '1';
                    show_frame <= '0';
                end if;
            end if;

            if stream_end_i = '1' then
                discard_frame <= '0';
            end if;
        end if;
    end process;
end architecture;
