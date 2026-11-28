library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Converts the existing 32-bit RGB565 frame words into an RGB888 pixel
-- stream. The FIFO read side and this adapter share the HDMI pixel clock.
--
-- Word layout is inherited from rgb565_frame_packer:
--   [31:16] = first/left pixel, [15:0] = second/right pixel.
-- A frame_start_i pulse starts a one-shot read after the frame is available.
entity rgb565_fifo_stream is
    generic (
        G_FRAME_WIDTH  : positive := 640;
        G_FRAME_HEIGHT : positive := 480
    );
    port (
        clk                 : in  std_logic;
        rst_n               : in  std_logic;
        frame_start_i       : in  std_logic;

        fifo_empty_i        : in  std_logic;
        fifo_rd_en_o        : out std_logic;
        fifo_data_i         : in  std_logic_vector(31 downto 0);
        fifo_valid_i        : in  std_logic;

        pixel_valid_o       : out std_logic;
        pixel_ready_i       : in  std_logic;
        pixel_data_o        : out std_logic_vector(23 downto 0);
        pixel_sof_o         : out std_logic;

        frame_done_o        : out std_logic;
        error_o             : out std_logic
    );
end entity;

architecture rtl of rgb565_fifo_stream is
    constant C_TOTAL_PIXELS : positive := G_FRAME_WIDTH * G_FRAME_HEIGHT;

    type state_t is (
        ST_IDLE,
        ST_REQUEST_WORD,
        ST_WAIT_WORD,
        ST_PIXEL_0,
        ST_PIXEL_1,
        ST_DONE
    );

    signal state            : state_t := ST_IDLE;
    signal word_reg         : std_logic_vector(31 downto 0) := (others => '0');
    signal pixel_count      : natural range 0 to C_TOTAL_PIXELS := 0;
    signal frame_done_reg   : std_logic := '0';
    signal error_reg        : std_logic := '0';

    function expand_rgb565(pixel : std_logic_vector(15 downto 0))
        return std_logic_vector is
        variable r5 : std_logic_vector(4 downto 0);
        variable g6 : std_logic_vector(5 downto 0);
        variable b5 : std_logic_vector(4 downto 0);
        variable rgb : std_logic_vector(23 downto 0);
    begin
        r5 := pixel(15 downto 11);
        g6 := pixel(10 downto 5);
        b5 := pixel(4 downto 0);

        rgb(23 downto 16) := r5 & r5(4 downto 2);
        rgb(15 downto 8)  := g6 & g6(5 downto 4);
        rgb(7 downto 0)   := b5 & b5(4 downto 2);
        return rgb;
    end function;

begin
    assert (G_FRAME_WIDTH mod 2) = 0
        report "RGB565 FIFO stream requires an even frame width"
        severity failure;

    fifo_rd_en_o  <= '1' when (state = ST_REQUEST_WORD) and (fifo_empty_i = '0') else '0';
    pixel_valid_o <= '1' when (state = ST_PIXEL_0) or (state = ST_PIXEL_1) else '0';
    pixel_data_o  <= expand_rgb565(word_reg(31 downto 16)) when state = ST_PIXEL_0 else
                     expand_rgb565(word_reg(15 downto 0)) when state = ST_PIXEL_1 else
                     (others => '0');
    pixel_sof_o   <= '1' when (state = ST_PIXEL_0) and (pixel_count = 0) else '0';
    frame_done_o  <= frame_done_reg;
    error_o       <= error_reg;

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            state          <= ST_IDLE;
            word_reg       <= (others => '0');
            pixel_count    <= 0;
            frame_done_reg <= '0';
            error_reg      <= '0';
        elsif rising_edge(clk) then
            frame_done_reg <= '0';

            if (frame_start_i = '1') and
               (state /= ST_IDLE) and (state /= ST_DONE) then
                error_reg <= '1';
            end if;

            case state is
                when ST_IDLE =>
                    if frame_start_i = '1' then
                        pixel_count <= 0;
                        error_reg <= '0';
                        state <= ST_REQUEST_WORD;
                    end if;

                when ST_REQUEST_WORD =>
                    if fifo_empty_i = '0' then
                        state <= ST_WAIT_WORD;
                    end if;

                when ST_WAIT_WORD =>
                    if fifo_valid_i = '1' then
                        word_reg <= fifo_data_i;
                        state <= ST_PIXEL_0;
                    end if;

                when ST_PIXEL_0 =>
                    if pixel_ready_i = '1' then
                        pixel_count <= pixel_count + 1;
                        state <= ST_PIXEL_1;
                    end if;

                when ST_PIXEL_1 =>
                    if pixel_ready_i = '1' then
                        if pixel_count = C_TOTAL_PIXELS - 1 then
                            frame_done_reg <= '1';
                            state <= ST_DONE;
                        else
                            pixel_count <= pixel_count + 1;
                            state <= ST_REQUEST_WORD;
                        end if;
                    end if;

                when ST_DONE =>
                    if frame_start_i = '1' then
                        pixel_count <= 0;
                        error_reg <= '0';
                        state <= ST_REQUEST_WORD;
                    end if;

                when others =>
                    error_reg <= '1';
                    state <= ST_IDLE;
            end case;
        end if;
    end process;
end architecture;
