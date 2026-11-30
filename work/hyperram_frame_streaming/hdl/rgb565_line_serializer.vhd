library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Reads 32-bit FIFO words containing two RGB565 pixels.
-- Emits one RGB888 pixel per accepted pixel clock:
--   first  = fifo_rd_data_i(31 downto 16)
--   second = fifo_rd_data_i(15 downto 0)
--
-- pixel_valid_o / pixel_ready_i form a standard ready/valid interface.
-- pixel_data_o remains stable while pixel_valid_o='1' and pixel_ready_i='0'.
--
-- zero_fill_i is sticky for the rest of the frame. The pixel currently
-- presented is allowed to complete; every subsequent pixel is RGB888 zero.
-- Any FIFO response already outstanding when zero-fill takes effect is
-- discarded. No new FIFO reads are issued afterward.
entity rgb565_line_serializer is
    generic (
        G_FRAME_WIDTH         : positive := 640;
        G_FRAME_HEIGHT        : positive := 480;
        G_FIFO_TIMEOUT_CYCLES : positive := 100000
    );
    port (
        pixel_clk            : in  std_logic;
        rst_n                : in  std_logic;

        zero_fill_i          : in  std_logic;
        line_ready_i         : in  std_logic;
        line_ack_i           : in  std_logic;
        line_retry_i         : in  std_logic;
        line_consumed_o      : out std_logic;
        frame_stream_done_o  : out std_logic;
        error_o              : out std_logic;

        fifo_rd_en_o         : out std_logic;
        fifo_rd_data_i       : in  std_logic_vector(31 downto 0);
        fifo_rd_valid_i      : in  std_logic;
        fifo_rd_empty_i      : in  std_logic;

        pixel_data_o         : out std_logic_vector(23 downto 0);
        pixel_valid_o        : out std_logic;
        pixel_ready_i        : in  std_logic;

        readback_crc_o       : out std_logic_vector(31 downto 0);
        raw_byte_count_o     : out unsigned(31 downto 0);
        word_count_o         : out unsigned(31 downto 0);
        pixel_count_o        : out unsigned(31 downto 0);
        line_count_o         : out unsigned(15 downto 0)
    );
end entity;

architecture rtl of rgb565_line_serializer is
    constant C_PIXELS_PER_WORD : positive := 2;
    constant C_WORDS_PER_LINE  : positive := G_FRAME_WIDTH / C_PIXELS_PER_WORD;

    type state_t is (
        ST_WAIT_LINE_READY,
        ST_REQUEST_WORD,
        ST_WAIT_WORD,
        ST_OUTPUT_PIXEL,
        ST_WAIT_LINE_COMMIT,
        ST_WAIT_LINE_DROP,
        ST_WAIT_RETRY_DROP,
        ST_FRAME_DONE,
        ST_ERROR
    );

    signal state : state_t := ST_WAIT_LINE_READY;

    signal line_ready_meta : std_logic := '0';
    signal line_ready_sync : std_logic := '0';
    attribute async_reg : string;
    attribute async_reg of line_ready_meta : signal is "true";
    attribute async_reg of line_ready_sync : signal is "true";

    signal word_reg          : std_logic_vector(31 downto 0) := (others => '0');
    signal pixel_select      : std_logic := '0'; -- 0: upper/first, 1: lower/second
    signal pixels_this_line  : natural range 0 to G_FRAME_WIDTH := 0;
    signal lines_completed   : natural range 0 to G_FRAME_HEIGHT := 0;
    signal wait_count        : natural range 0 to G_FIFO_TIMEOUT_CYCLES := 0;

    signal pixel_data_reg    : std_logic_vector(23 downto 0) := (others => '0');
    signal zero_fill_active  : std_logic := '0';
    signal frame_complete_latched : std_logic := '0';

    signal line_consumed_reg : std_logic := '0';
    signal frame_done_reg    : std_logic := '0';
    signal error_reg         : std_logic := '0';

    signal crc_reg           : std_logic_vector(31 downto 0) := x"FFFFFFFF";
    signal raw_byte_count_reg: unsigned(31 downto 0) := (others => '0');
    signal word_count_reg    : unsigned(31 downto 0) := (others => '0');
    signal pixel_count_reg   : unsigned(31 downto 0) := (others => '0');

    function crc32_byte(
        crc_in  : std_logic_vector(31 downto 0);
        data_in : std_logic_vector(7 downto 0)
    ) return std_logic_vector is
        variable c         : unsigned(31 downto 0) := unsigned(crc_in);
        variable feedback  : std_logic;
        constant POLY      : unsigned(31 downto 0) := x"04C11DB7";
    begin
        for i in 7 downto 0 loop
            feedback := c(31) xor data_in(i);
            c := shift_left(c, 1);
            if feedback = '1' then
                c := c xor POLY;
            end if;
        end loop;
        return std_logic_vector(c);
    end function;

    function expand_rgb565(pixel : std_logic_vector(15 downto 0))
        return std_logic_vector is
        variable r5 : std_logic_vector(4 downto 0);
        variable g6 : std_logic_vector(5 downto 0);
        variable b5 : std_logic_vector(4 downto 0);
        variable r8 : std_logic_vector(7 downto 0);
        variable g8 : std_logic_vector(7 downto 0);
        variable b8 : std_logic_vector(7 downto 0);
    begin
        r5 := pixel(15 downto 11);
        g6 := pixel(10 downto 5);
        b5 := pixel(4 downto 0);
        r8 := r5 & r5(4 downto 2);
        g8 := g6 & g6(5 downto 4);
        b8 := b5 & b5(4 downto 2);
        return r8 & g8 & b8;
    end function;

begin
    assert (G_FRAME_WIDTH mod 2) = 0
        report "G_FRAME_WIDTH must be even (two RGB565 pixels per FIFO word)"
        severity failure;

    assert G_FIFO_TIMEOUT_CYCLES > 0
        report "G_FIFO_TIMEOUT_CYCLES must be greater than zero"
        severity failure;

    -- FIFO read is accepted on the rising edge while in ST_REQUEST_WORD.
    fifo_rd_en_o <= '1' when
        state = ST_REQUEST_WORD and
        fifo_rd_empty_i = '0' and
        zero_fill_active = '0' and
        zero_fill_i = '0'
        else '0';

    pixel_data_o  <= pixel_data_reg;
    pixel_valid_o <= '1' when state = ST_OUTPUT_PIXEL else '0';

    line_consumed_o     <= line_consumed_reg;
    frame_stream_done_o <= frame_done_reg;
    error_o             <= error_reg;
    readback_crc_o      <= crc_reg;
    raw_byte_count_o    <= raw_byte_count_reg;
    word_count_o        <= word_count_reg;
    pixel_count_o       <= pixel_count_reg;
    line_count_o        <= to_unsigned(lines_completed, line_count_o'length);

    process(pixel_clk, rst_n)
        variable crc_v : std_logic_vector(31 downto 0);
        variable pixel_v : std_logic_vector(15 downto 0);
    begin
        if rst_n = '0' then
            state                  <= ST_WAIT_LINE_READY;
            line_ready_meta        <= '0';
            line_ready_sync        <= '0';
            word_reg               <= (others => '0');
            pixel_select           <= '0';
            pixels_this_line       <= 0;
            lines_completed        <= 0;
            wait_count             <= 0;
            pixel_data_reg         <= (others => '0');
            zero_fill_active       <= '0';
            frame_complete_latched <= '0';
            line_consumed_reg      <= '0';
            frame_done_reg         <= '0';
            error_reg              <= '0';
            crc_reg                <= x"FFFFFFFF";
            raw_byte_count_reg     <= (others => '0');
            word_count_reg         <= (others => '0');
            pixel_count_reg        <= (others => '0');

        elsif rising_edge(pixel_clk) then
            line_ready_meta   <= line_ready_i;
            line_ready_sync   <= line_ready_meta;
            line_consumed_reg <= '0';
            frame_done_reg    <= '0';

            -- Sticky until reset: zero-fill applies to the rest of this frame.
            if zero_fill_i = '1' then
                zero_fill_active <= '1';
            end if;

            case state is
                when ST_WAIT_LINE_READY =>
                    if line_ready_sync = '1' then
                        pixels_this_line <= 0;
                        pixel_select     <= '0';
                        wait_count       <= 0;

                        if zero_fill_active = '1' or zero_fill_i = '1' then
                            pixel_data_reg <= (others => '0');
                            state <= ST_OUTPUT_PIXEL;
                        else
                            state <= ST_REQUEST_WORD;
                        end if;
                    end if;

                when ST_REQUEST_WORD =>
                    if zero_fill_active = '1' or zero_fill_i = '1' then
                        pixel_data_reg <= (others => '0');
                        state <= ST_OUTPUT_PIXEL;
                    elsif fifo_rd_empty_i = '0' then
                        wait_count <= 0;
                        state <= ST_WAIT_WORD;
                    elsif wait_count = G_FIFO_TIMEOUT_CYCLES - 1 then
                        error_reg <= '1';
                        state <= ST_ERROR;
                    else
                        wait_count <= wait_count + 1;
                    end if;

                when ST_WAIT_WORD =>
                    -- The FIFO read was already accepted. Wait for its
                    -- registered response; discard it if zero-fill arrived.
                    if fifo_rd_valid_i = '1' then
                        wait_count <= 0;

                        if zero_fill_active = '1' or zero_fill_i = '1' then
                            pixel_data_reg <= (others => '0');
                            state <= ST_OUTPUT_PIXEL;
                        else
                            word_reg <= fifo_rd_data_i;

                            crc_v := crc_reg;
                            crc_v := crc32_byte(crc_v, fifo_rd_data_i(31 downto 24));
                            crc_v := crc32_byte(crc_v, fifo_rd_data_i(23 downto 16));
                            crc_v := crc32_byte(crc_v, fifo_rd_data_i(15 downto 8));
                            crc_v := crc32_byte(crc_v, fifo_rd_data_i(7 downto 0));
                            crc_reg <= crc_v;

                            raw_byte_count_reg <= raw_byte_count_reg + 4;
                            word_count_reg     <= word_count_reg + 1;
                            pixel_select       <= '0';

                            pixel_v := fifo_rd_data_i(31 downto 16);
                            pixel_data_reg <= expand_rgb565(pixel_v);
                            state <= ST_OUTPUT_PIXEL;
                        end if;
                    elsif wait_count = G_FIFO_TIMEOUT_CYCLES - 1 then
                        error_reg <= '1';
                        state <= ST_ERROR;
                    else
                        wait_count <= wait_count + 1;
                    end if;

                when ST_OUTPUT_PIXEL =>
                    -- The current 24-bit pixel is held unchanged until accepted.
                    if pixel_ready_i = '1' then
                        pixel_count_reg  <= pixel_count_reg + 1;
                        pixels_this_line <= pixels_this_line + 1;

                        if pixels_this_line = G_FRAME_WIDTH - 1 then
                            -- Exactly one complete line has been emitted.
                            line_consumed_reg <= '1';
                            state <= ST_WAIT_LINE_COMMIT;

                        elsif zero_fill_active = '1' or zero_fill_i = '1' then
                            -- Current pixel completed; every following pixel is zero.
                            zero_fill_active <= '1';
                            pixel_data_reg <= (others => '0');
                            state <= ST_OUTPUT_PIXEL;

                        elsif pixel_select = '0' then
                            -- First pixel of the word accepted; present second pixel.
                            pixel_select <= '1';
                            pixel_v := word_reg(15 downto 0);
                            pixel_data_reg <= expand_rgb565(pixel_v);
                            state <= ST_OUTPUT_PIXEL;

                        else
                            -- Both pixels from this word have been accepted.
                            pixel_select <= '0';
                            state <= ST_REQUEST_WORD;
                        end if;
                    end if;

                when ST_WAIT_LINE_COMMIT =>
                    if line_retry_i = '1' then
                        -- This interface has no FIFO rewind/replay mechanism.
                        -- Retrying a line here would silently duplicate/skip data.
                        error_reg <= '1';
                        state <= ST_ERROR;

                    elsif line_ack_i = '1' then
                        if lines_completed < G_FRAME_HEIGHT then
                            lines_completed <= lines_completed + 1;
                        end if;

                        if lines_completed = G_FRAME_HEIGHT - 1 then
                            frame_complete_latched <= '1';
                            frame_done_reg <= '1';
                        end if;

                        state <= ST_WAIT_LINE_DROP;
                    end if;

                when ST_WAIT_LINE_DROP =>
                    if line_ready_sync = '0' then
                        if frame_complete_latched = '1' then
                            state <= ST_FRAME_DONE;
                        else
                            state <= ST_WAIT_LINE_READY;
                        end if;
                    end if;

                when ST_WAIT_RETRY_DROP =>
                    if line_ready_sync = '0' then
                        state <= ST_WAIT_LINE_READY;
                    end if;

                when ST_FRAME_DONE =>
                    state <= ST_FRAME_DONE;

                when ST_ERROR =>
                    state <= ST_ERROR;

                when others =>
                    error_reg <= '1';
                    state <= ST_ERROR;
            end case;
        end if;
    end process;
end architecture;
