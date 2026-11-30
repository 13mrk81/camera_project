library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Continuous HyperRAM frame readout:
--   abstract HyperRAM read channel -> burst-reserved async FIFO -> RGB565
--   serializer -> pixel-level ready/valid output.
--
-- frame_written_i and valid_pixel_count_i are in mem_clk domain.
-- Pixel frame metadata crosses as a bundled-data toggle handshake. The count
-- bus is held stable until the serializer-complete acknowledgement returns.
-- This block does not generate HDMI timing; the downstream video timing
-- generator supplies pixel_ready_i and consumes the pixel stream.
entity hyperram_line_readout is
    generic (
        G_FRAME_WIDTH          : positive := 640;
        G_FRAME_HEIGHT         : positive := 480;
        G_ADDR_WIDTH           : positive := 22;
        G_BASE_ADDR            : std_logic_vector(G_ADDR_WIDTH - 1 downto 0) := (others => '0');
        G_BURST_WORDS          : positive := 8;
        G_BURST_ADDR_STRIDE    : positive := 16;
        G_FIFO_ADDR_BITS       : positive := 9;
        G_READ_TIMEOUT_CYCLES  : positive := 100000
    );
    port (
        mem_clk                : in  std_logic;
        pixel_clk              : in  std_logic;
        mem_rst_n              : in  std_logic;
        pixel_rst_n            : in  std_logic;

        frame_written_i        : in  std_logic;
        valid_pixel_count_i    : in  unsigned(31 downto 0);
        frame_ready_o          : out std_logic;

        mem_rd_cmd_valid_o     : out std_logic;
        mem_rd_cmd_ready_i     : in  std_logic;
        mem_rd_addr_o          : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        mem_rd_data_i          : in  std_logic_vector(31 downto 0);
        mem_rd_data_valid_i    : in  std_logic;

        pixel_data_o           : out std_logic_vector(23 downto 0);
        pixel_valid_o          : out std_logic;
        pixel_ready_i          : in  std_logic;

        frame_read_done_o      : out std_logic;
        serializer_done_o      : out std_logic;
        reader_busy_o          : out std_logic;
        serializer_busy_o      : out std_logic;
        reader_error_o         : out std_logic;
        addr_check_error_o     : out std_logic;
        serializer_error_o     : out std_logic;

        fifo_write_level_o     : out unsigned(G_FIFO_ADDR_BITS downto 0);
        readback_crc_o         : out std_logic_vector(31 downto 0);
        read_ingress_crc_o     : out std_logic_vector(31 downto 0);
        read_ingress_word_count_o : out unsigned(31 downto 0);
        read_word_count_o      : out unsigned(31 downto 0);
        pixel_count_o          : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of hyperram_line_readout is
    signal fifo_wr_en       : std_logic;
    signal fifo_wr_data     : std_logic_vector(31 downto 0);
    signal fifo_full        : std_logic;
    signal fifo_wr_level    : unsigned(G_FIFO_ADDR_BITS downto 0);
    signal fifo_rd_en       : std_logic;
    signal fifo_rd_data     : std_logic_vector(31 downto 0);
    signal fifo_rd_valid    : std_logic;
    signal fifo_rd_empty    : std_logic;

    signal frame_count_mem  : unsigned(31 downto 0) := (others => '0');
    signal frame_toggle_mem : std_logic := '0';
    signal frame_toggle_p1  : std_logic := '0';
    signal frame_toggle_p2  : std_logic := '0';
    signal frame_toggle_seen: std_logic := '0';
    signal frame_count_pixel: unsigned(31 downto 0) := (others => '0');
    signal frame_start_pixel: std_logic := '0';

    signal serializer_done_pixel : std_logic;
    signal serializer_done_toggle: std_logic := '0';
    signal done_toggle_m1         : std_logic := '0';
    signal done_toggle_m2         : std_logic := '0';
    signal done_toggle_seen       : std_logic := '0';
    signal serializer_done_mem    : std_logic := '0';

    signal frame_read_done        : std_logic;
    signal reader_busy            : std_logic;
    signal reader_error           : std_logic;
    signal addr_error             : std_logic;
    signal serializer_error       : std_logic;

    attribute async_reg : string;
    attribute async_reg of frame_toggle_p1 : signal is "true";
    attribute async_reg of frame_toggle_p2 : signal is "true";
    attribute async_reg of done_toggle_m1 : signal is "true";
    attribute async_reg of done_toggle_m2 : signal is "true";
begin
    u_output_fifo : entity work.async_fifo_32
        generic map (
            G_ADDR_BITS => G_FIFO_ADDR_BITS
        )
        port map (
            wr_rst_n   => mem_rst_n,
            rd_rst_n   => pixel_rst_n,
            wr_clk     => mem_clk,
            wr_en_i    => fifo_wr_en,
            wr_data_i  => fifo_wr_data,
            wr_full_o  => fifo_full,
            wr_level_o => fifo_wr_level,
            rd_clk     => pixel_clk,
            rd_en_i    => fifo_rd_en,
            rd_data_o  => fifo_rd_data,
            rd_valid_o => fifo_rd_valid,
            rd_empty_o => fifo_rd_empty,
            rd_level_o => open
        );

    u_frame_reader : entity work.hyperram_line_reader
        generic map (
            G_FRAME_WIDTH          => G_FRAME_WIDTH,
            G_FRAME_HEIGHT         => G_FRAME_HEIGHT,
            G_ADDR_WIDTH           => G_ADDR_WIDTH,
            G_BASE_ADDR            => G_BASE_ADDR,
            G_BURST_WORDS          => G_BURST_WORDS,
            G_BURST_ADDR_STRIDE    => G_BURST_ADDR_STRIDE,
            G_FIFO_ADDR_BITS       => G_FIFO_ADDR_BITS,
            G_READ_TIMEOUT_CYCLES  => G_READ_TIMEOUT_CYCLES
        )
        port map (
            clk                       => mem_clk,
            rst_n                     => mem_rst_n,
            frame_written_i           => frame_written_i,
            valid_pixel_count_i       => valid_pixel_count_i,
            serializer_done_i         => serializer_done_mem,
            rd_cmd_valid_o            => mem_rd_cmd_valid_o,
            rd_cmd_ready_i            => mem_rd_cmd_ready_i,
            rd_cmd_addr_o             => mem_rd_addr_o,
            rd_data_i                 => mem_rd_data_i,
            rd_data_valid_i           => mem_rd_data_valid_i,
            fifo_wr_en_o              => fifo_wr_en,
            fifo_wr_data_o            => fifo_wr_data,
            fifo_wr_full_i            => fifo_full,
            fifo_wr_level_i           => fifo_wr_level,
            frame_ready_o             => frame_ready_o,
            frame_read_done_o         => frame_read_done,
            busy_o                    => reader_busy,
            error_o                   => reader_error,
            addr_check_error_o        => addr_error,
            read_ingress_crc_o        => read_ingress_crc_o,
            read_ingress_word_count_o => read_ingress_word_count_o,
            burst_index_o             => open
        );

    u_pixel_serializer : entity work.rgb565_line_serializer
        generic map (
            G_FRAME_WIDTH         => G_FRAME_WIDTH,
            G_FRAME_HEIGHT        => G_FRAME_HEIGHT,
            G_FIFO_TIMEOUT_CYCLES => G_READ_TIMEOUT_CYCLES
        )
        port map (
            pixel_clk           => pixel_clk,
            rst_n               => pixel_rst_n,
            frame_start_i       => frame_start_pixel,
            valid_pixel_count_i => frame_count_pixel,
            fifo_rd_en_o        => fifo_rd_en,
            fifo_rd_data_i      => fifo_rd_data,
            fifo_rd_valid_i     => fifo_rd_valid,
            fifo_rd_empty_i     => fifo_rd_empty,
            pixel_data_o        => pixel_data_o,
            pixel_valid_o       => pixel_valid_o,
            pixel_ready_i       => pixel_ready_i,
            frame_done_o        => serializer_done_pixel,
            busy_o              => serializer_busy_o,
            error_o             => serializer_error,
            readback_crc_o      => readback_crc_o,
            raw_byte_count_o    => open,
            word_count_o        => read_word_count_o,
            pixel_count_o       => pixel_count_o
        );

    -- Bundled-data frame descriptor transfer: source holds frame_count_mem
    -- stable until the returned serializer-done toggle permits the next frame.
    process(mem_clk, mem_rst_n)
    begin
        if mem_rst_n = '0' then
            frame_count_mem <= (others => '0');
            frame_toggle_mem <= '0';
            done_toggle_m1 <= '0';
            done_toggle_m2 <= '0';
            done_toggle_seen <= '0';
            serializer_done_mem <= '0';
        elsif rising_edge(mem_clk) then
            done_toggle_m1 <= serializer_done_toggle;
            done_toggle_m2 <= done_toggle_m1;
            serializer_done_mem <= '0';

            if done_toggle_m2 /= done_toggle_seen then
                done_toggle_seen <= done_toggle_m2;
                serializer_done_mem <= '1';
            end if;

            if frame_written_i = '1' and frame_ready_o = '1' then
                frame_count_mem <= valid_pixel_count_i;
                frame_toggle_mem <= not frame_toggle_mem;
            end if;
        end if;
    end process;

    process(pixel_clk, pixel_rst_n)
    begin
        if pixel_rst_n = '0' then
            frame_toggle_p1 <= '0';
            frame_toggle_p2 <= '0';
            frame_toggle_seen <= '0';
            frame_count_pixel <= (others => '0');
            frame_start_pixel <= '0';
            serializer_done_toggle <= '0';
        elsif rising_edge(pixel_clk) then
            frame_toggle_p1 <= frame_toggle_mem;
            frame_toggle_p2 <= frame_toggle_p1;
            frame_start_pixel <= '0';

            if frame_toggle_p2 /= frame_toggle_seen then
                frame_toggle_seen <= frame_toggle_p2;
                frame_count_pixel <= frame_count_mem;
                frame_start_pixel <= '1';
            end if;

            if serializer_done_pixel = '1' then
                serializer_done_toggle <= not serializer_done_toggle;
            end if;
        end if;
    end process;

    frame_read_done_o  <= frame_read_done;
    serializer_done_o  <= serializer_done_pixel;
    reader_busy_o      <= reader_busy;
    reader_error_o     <= reader_error;
    addr_check_error_o <= addr_error;
    serializer_error_o <= serializer_error;
    fifo_write_level_o <= fifo_wr_level;
end architecture;
