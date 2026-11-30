library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Continuous RGB565-to-RGB888 frame serializer.
-- The output is a pixel-level ready/valid stream; data is held stable while
-- valid is high and ready is low. After valid_pixel_count_i real pixels,
-- black pixels are emitted up to the configured frame size.
entity rgb565_line_serializer is
    generic (
        G_FRAME_WIDTH          : positive := 640;
        G_FRAME_HEIGHT         : positive := 480;
        G_FIFO_TIMEOUT_CYCLES  : positive := 100000
    );
    port (
        pixel_clk              : in  std_logic;
        rst_n                  : in  std_logic;
        frame_start_i          : in  std_logic;
        valid_pixel_count_i    : in  unsigned(31 downto 0);

        fifo_rd_en_o           : out std_logic;
        fifo_rd_data_i         : in  std_logic_vector(31 downto 0);
        fifo_rd_valid_i        : in  std_logic;
        fifo_rd_empty_i        : in  std_logic;

        pixel_data_o           : out std_logic_vector(23 downto 0);
        pixel_valid_o          : out std_logic;
        pixel_ready_i          : in  std_logic;
        frame_done_o           : out std_logic;
        busy_o                 : out std_logic;
        error_o                : out std_logic;
        readback_crc_o         : out std_logic_vector(31 downto 0);
        raw_byte_count_o       : out unsigned(31 downto 0);
        word_count_o           : out unsigned(31 downto 0);
        pixel_count_o          : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of rgb565_line_serializer is
    constant C_TOTAL_PIXELS : positive := G_FRAME_WIDTH * G_FRAME_HEIGHT;
    type state_t is (ST_IDLE, ST_NEED_WORD, ST_WAIT_WORD,
                     ST_OUTPUT_REAL, ST_OUTPUT_BLACK);
    signal state : state_t := ST_IDLE;

    signal word_reg          : std_logic_vector(31 downto 0) := (others => '0');
    signal pixel_data_reg    : std_logic_vector(23 downto 0) := (others => '0');
    signal second_pixel      : std_logic := '0';
    signal valid_remaining  : natural range 0 to C_TOTAL_PIXELS := 0;
    signal total_remaining  : natural range 0 to C_TOTAL_PIXELS := 0;
    signal timeout_count    : natural range 0 to G_FIFO_TIMEOUT_CYCLES := 0;
    signal frame_done_reg   : std_logic := '0';
    signal error_reg        : std_logic := '0';
    signal crc_reg          : std_logic_vector(31 downto 0) := x"FFFFFFFF";
    signal raw_bytes_reg    : unsigned(31 downto 0) := (others => '0');
    signal words_reg        : unsigned(31 downto 0) := (others => '0');
    signal pixels_reg       : unsigned(31 downto 0) := (others => '0');

    function crc32_byte(crc_in : std_logic_vector(31 downto 0);
                        data_in : std_logic_vector(7 downto 0)) return std_logic_vector is
        variable c : unsigned(31 downto 0) := unsigned(crc_in);
        variable feedback : std_logic;
        constant POLY : unsigned(31 downto 0) := x"04C11DB7";
    begin
        for i in 7 downto 0 loop
            feedback := c(31) xor data_in(i);
            c := shift_left(c, 1);
            if feedback = '1' then c := c xor POLY; end if;
        end loop;
        return std_logic_vector(c);
    end function;

    function crc32_word(crc_in : std_logic_vector(31 downto 0);
                        data_in : std_logic_vector(31 downto 0)) return std_logic_vector is
        variable c : std_logic_vector(31 downto 0) := crc_in;
    begin
        c := crc32_byte(c, data_in(31 downto 24));
        c := crc32_byte(c, data_in(23 downto 16));
        c := crc32_byte(c, data_in(15 downto 8));
        c := crc32_byte(c, data_in(7 downto 0));
        return c;
    end function;

    function expand_rgb565(pixel : std_logic_vector(15 downto 0))
        return std_logic_vector is
        variable r5 : std_logic_vector(4 downto 0);
        variable g6 : std_logic_vector(5 downto 0);
        variable b5 : std_logic_vector(4 downto 0);
    begin
        r5 := pixel(15 downto 11);
        g6 := pixel(10 downto 5);
        b5 := pixel(4 downto 0);
        return (r5 & r5(4 downto 2)) &
               (g6 & g6(5 downto 4)) &
               (b5 & b5(4 downto 2));
    end function;
begin
    assert G_FIFO_TIMEOUT_CYCLES > 0
        report "FIFO timeout must be nonzero"
        severity failure;

    fifo_rd_en_o <= '1' when state = ST_NEED_WORD and fifo_rd_empty_i = '0'
                    else '0';
    pixel_data_o <= pixel_data_reg;
    pixel_valid_o <= '1' when state = ST_OUTPUT_REAL or state = ST_OUTPUT_BLACK
                     else '0';
    frame_done_o <= frame_done_reg;
    busy_o <= '0' when state = ST_IDLE else '1';
    error_o <= error_reg;
    readback_crc_o <= crc_reg;
    raw_byte_count_o <= raw_bytes_reg;
    word_count_o <= words_reg;
    pixel_count_o <= pixels_reg;

    process(pixel_clk, rst_n)
        variable requested_pixels : natural;
        variable crc_v : std_logic_vector(31 downto 0);
        variable selected_pixel : std_logic_vector(15 downto 0);
    begin
        if rst_n = '0' then
            state <= ST_IDLE;
            word_reg <= (others => '0');
            pixel_data_reg <= (others => '0');
            second_pixel <= '0';
            valid_remaining <= 0;
            total_remaining <= 0;
            timeout_count <= 0;
            frame_done_reg <= '0';
            error_reg <= '0';
            crc_reg <= x"FFFFFFFF";
            raw_bytes_reg <= (others => '0');
            words_reg <= (others => '0');
            pixels_reg <= (others => '0');
        elsif rising_edge(pixel_clk) then
            frame_done_reg <= '0';

            case state is
                when ST_IDLE =>
                    if frame_start_i = '1' then
                        requested_pixels := to_integer(valid_pixel_count_i);
                        if requested_pixels > C_TOTAL_PIXELS then
                            error_reg <= '1';
                        else
                            valid_remaining <= requested_pixels;
                            total_remaining <= C_TOTAL_PIXELS;
                            timeout_count <= 0;
                            crc_reg <= x"FFFFFFFF";
                            raw_bytes_reg <= (others => '0');
                            words_reg <= (others => '0');
                            pixels_reg <= (others => '0');
                            if requested_pixels = 0 then
                                pixel_data_reg <= (others => '0');
                                state <= ST_OUTPUT_BLACK;
                            else
                                state <= ST_NEED_WORD;
                            end if;
                        end if;
                    end if;

                when ST_NEED_WORD =>
                    if fifo_rd_empty_i = '0' then
                        timeout_count <= 0;
                        state <= ST_WAIT_WORD;
                    elsif timeout_count = G_FIFO_TIMEOUT_CYCLES - 1 then
                        error_reg <= '1';
                        state <= ST_IDLE;
                    else
                        timeout_count <= timeout_count + 1;
                    end if;

                when ST_WAIT_WORD =>
                    if fifo_rd_valid_i = '1' then
                        word_reg <= fifo_rd_data_i;
                        second_pixel <= '0';
                        crc_v := crc32_word(crc_reg, fifo_rd_data_i);
                        crc_reg <= crc_v;
                        raw_bytes_reg <= raw_bytes_reg + 4;
                        words_reg <= words_reg + 1;
                        selected_pixel := fifo_rd_data_i(31 downto 16);
                        pixel_data_reg <= expand_rgb565(selected_pixel);
                        timeout_count <= 0;
                        state <= ST_OUTPUT_REAL;
                    elsif timeout_count = G_FIFO_TIMEOUT_CYCLES - 1 then
                        error_reg <= '1';
                        state <= ST_IDLE;
                    else
                        timeout_count <= timeout_count + 1;
                    end if;

                when ST_OUTPUT_REAL =>
                    if pixel_ready_i = '1' then
                        pixels_reg <= pixels_reg + 1;
                        total_remaining <= total_remaining - 1;
                        valid_remaining <= valid_remaining - 1;

                        if total_remaining = 1 then
                            frame_done_reg <= '1';
                            state <= ST_IDLE;
                        elsif valid_remaining = 1 then
                            pixel_data_reg <= (others => '0');
                            state <= ST_OUTPUT_BLACK;
                        elsif second_pixel = '0' then
                            second_pixel <= '1';
                            selected_pixel := word_reg(15 downto 0);
                            pixel_data_reg <= expand_rgb565(selected_pixel);
                        else
                            second_pixel <= '0';
                            state <= ST_NEED_WORD;
                        end if;
                    end if;

                when ST_OUTPUT_BLACK =>
                    if pixel_ready_i = '1' then
                        pixels_reg <= pixels_reg + 1;
                        total_remaining <= total_remaining - 1;
                        if total_remaining = 1 then
                            frame_done_reg <= '1';
                            state <= ST_IDLE;
                        end if;
                    end if;
            end case;
        end if;
    end process;
end architecture;
