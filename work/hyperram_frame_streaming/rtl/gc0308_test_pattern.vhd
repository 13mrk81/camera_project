library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Free-running 8-bit GC0308-style DVP. Data changes on falling PCLK edges.
-- VSYNC is high over the frame, HREF over each RGB565 line, MSB first.
entity gc0308_test_pattern is
    generic (
        G_WIDTH       : positive := 640;
        G_HEIGHT      : positive := 480;
        G_LINE_CLOCKS : positive := 1600;
        G_FRAME_LINES : positive := 500
    );
    port (
        pclk, rst_n   : in  std_logic;
        vsync_o       : out std_logic;
        href_o        : out std_logic;
        data_o        : out std_logic_vector(7 downto 0);
        frame_start_o : out std_logic
    );
end entity;

architecture rtl of gc0308_test_pattern is
    constant C_LINE_FIRST_BYTE : positive := 16;
    constant C_FIRST_LINE      : positive := 2;
    constant C_FRAME_END       : positive := C_FIRST_LINE + G_HEIGHT;
    subtype rgb565_t is std_logic_vector(15 downto 0);
    type bar_colors_t is array (0 to 7) of rgb565_t;
    constant C_BARS : bar_colors_t :=
        (x"FFFF", x"FFE0", x"07FF", x"07E0", x"F81F", x"F800", x"001F", x"0000");

    signal column_byte : natural range 0 to G_LINE_CLOCKS - 1 := 0;
    signal line_number : natural range 0 to G_FRAME_LINES - 1 := 0;
    signal marker_x    : natural range 0 to G_WIDTH - 1 := 0;
    signal marker_end  : natural range 0 to G_WIDTH - 1;
    signal bar_index   : natural range 0 to 7;
    signal pixel_x     : natural range 0 to G_LINE_CLOCKS / 2;
    signal color, row_signature : rgb565_t;
begin
    assert G_WIDTH mod 8 = 0 and G_WIDTH >= 8 severity failure;
    assert G_LINE_CLOCKS > C_LINE_FIRST_BYTE + 2 * G_WIDTH severity failure;
    assert G_FRAME_LINES > C_FRAME_END and G_HEIGHT <= 4096 severity failure;

    pixel_x <= (column_byte - C_LINE_FIRST_BYTE) / 2
               when column_byte >= C_LINE_FIRST_BYTE else 0;
    marker_end <= marker_x + 7;
    bar_index <= 0 when pixel_x < G_WIDTH / 8 else
                 1 when pixel_x < G_WIDTH / 4 else
                 2 when pixel_x < 3 * G_WIDTH / 8 else
                 3 when pixel_x < G_WIDTH / 2 else
                 4 when pixel_x < 5 * G_WIDTH / 8 else
                 5 when pixel_x < 3 * G_WIDTH / 4 else
                 6 when pixel_x < 7 * G_WIDTH / 8 else 7;

    -- The rightmost eight pixels also encode row and pixel position. They
    -- expose line swaps and 32-bit word byte-order errors in a pixel check.
    row_signature <= std_logic_vector(to_unsigned(
        32768 + (line_number - C_FIRST_LINE) * 8 + (pixel_x mod 8), 16))
        when line_number >= C_FIRST_LINE and line_number < C_FRAME_END
        else (others => '0');
    color <= row_signature when pixel_x >= G_WIDTH - 8 else
             not C_BARS(bar_index) when pixel_x >= marker_x and pixel_x <= marker_end else
             C_BARS(bar_index);

    process(pclk, rst_n)
    begin
        if rst_n = '0' then
            column_byte <= 0;
            line_number <= 0;
            marker_x <= 0;
            vsync_o <= '0';
            href_o <= '0';
            data_o <= (others => '0');
            frame_start_o <= '0';
        elsif falling_edge(pclk) then
            vsync_o <= '0';
            href_o <= '0';
            frame_start_o <= '0';

            if line_number < C_FRAME_END then
                vsync_o <= '1';
            end if;
            if line_number = 0 and column_byte = 0 then
                frame_start_o <= '1';
            end if;
            if line_number >= C_FIRST_LINE and line_number < C_FRAME_END and
               column_byte >= C_LINE_FIRST_BYTE and
               column_byte < C_LINE_FIRST_BYTE + 2 * G_WIDTH then
                href_o <= '1';
                if column_byte mod 2 = 0 then
                    data_o <= color(15 downto 8);
                else
                    data_o <= color(7 downto 0);
                end if;
            end if;

            if column_byte = G_LINE_CLOCKS - 1 then
                column_byte <= 0;
                if line_number = G_FRAME_LINES - 1 then
                    line_number <= 0;
                    if marker_x = G_WIDTH - 8 then
                        marker_x <= 0;
                    else
                        marker_x <= marker_x + 8;
                    end if;
                else
                    line_number <= line_number + 1;
                end if;
            else
                column_byte <= column_byte + 1;
            end if;
        end if;
    end process;
end architecture;
