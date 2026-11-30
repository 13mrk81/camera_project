library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Continuous frame reader for a 32-bit HyperRAM user interface.
-- One accepted command returns exactly G_BURST_WORDS response beats.
-- A complete burst is reserved in the output FIFO before its command is issued.
-- The final burst is always drained, but beats beyond the frame's valid word
-- count are deliberately discarded.
entity hyperram_line_reader is
    generic (
        G_FRAME_WIDTH          : positive := 640;
        G_FRAME_HEIGHT         : positive := 480;
        G_ADDR_WIDTH           : positive := 22;
        G_BASE_ADDR             : std_logic_vector(G_ADDR_WIDTH - 1 downto 0) := (others => '0');
        G_BURST_WORDS          : positive := 8;
        G_BURST_ADDR_STRIDE    : positive := 16;
        G_FIFO_ADDR_BITS       : positive := 9;
        G_READ_TIMEOUT_CYCLES  : positive := 100000
    );
    port (
        clk                    : in  std_logic;
        rst_n                  : in  std_logic;
        frame_written_i        : in  std_logic;
        valid_pixel_count_i    : in  unsigned(31 downto 0);
        serializer_done_i      : in  std_logic;

        rd_cmd_valid_o         : out std_logic;
        rd_cmd_ready_i         : in  std_logic;
        rd_cmd_addr_o          : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        rd_data_i              : in  std_logic_vector(31 downto 0);
        rd_data_valid_i        : in  std_logic;

        fifo_wr_en_o           : out std_logic;
        fifo_wr_data_o         : out std_logic_vector(31 downto 0);
        fifo_wr_full_i         : in  std_logic;
        fifo_wr_level_i        : in  unsigned(G_FIFO_ADDR_BITS downto 0);

        frame_ready_o          : out std_logic;
        frame_read_done_o      : out std_logic;
        busy_o                 : out std_logic;
        error_o                : out std_logic;
        addr_check_error_o     : out std_logic;
        read_ingress_crc_o     : out std_logic_vector(31 downto 0);
        read_ingress_word_count_o : out unsigned(31 downto 0);
        burst_index_o          : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of hyperram_line_reader is
    constant C_TOTAL_PIXELS : positive := G_FRAME_WIDTH * G_FRAME_HEIGHT;
    constant C_TOTAL_WORDS  : positive := C_TOTAL_PIXELS / 2;
    constant C_FIFO_DEPTH   : positive := 2 ** G_FIFO_ADDR_BITS;

    type state_t is (ST_WAIT_FRAME, ST_ISSUE_BURST, ST_WAIT_BURST,
                     ST_WAIT_SERIALIZER, ST_ERROR);
    signal state : state_t := ST_WAIT_FRAME;

    signal addr_reg           : unsigned(G_ADDR_WIDTH - 1 downto 0) := unsigned(G_BASE_ADDR);
    signal addr_ref_reg       : unsigned(G_ADDR_WIDTH - 1 downto 0) := unsigned(G_BASE_ADDR);
    signal words_remaining    : natural range 0 to C_TOTAL_WORDS := 0;
    signal burst_beats_left   : natural range 0 to G_BURST_WORDS := 0;
    signal timeout_count      : natural range 0 to G_READ_TIMEOUT_CYCLES := 0;
    signal burst_count        : unsigned(31 downto 0) := (others => '0');
    signal ingress_words      : unsigned(31 downto 0) := (others => '0');
    signal ingress_crc        : std_logic_vector(31 downto 0) := x"FFFFFFFF";
    signal error_reg          : std_logic := '0';
    signal addr_error_reg     : std_logic := '0';
    signal frame_read_done_reg: std_logic := '0';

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
begin
    assert (G_FRAME_WIDTH mod 2) = 0
        report "Frame width must be even: two RGB565 pixels per 32-bit word"
        severity failure;
    assert G_BURST_WORDS <= C_FIFO_DEPTH
        report "Output FIFO must hold at least one complete HyperRAM burst"
        severity failure;
    assert G_FIFO_ADDR_BITS >= 2
        report "Output FIFO address width must be at least two"
        severity failure;
    assert G_READ_TIMEOUT_CYCLES > 0
        report "Read timeout must be nonzero"
        severity failure;

    rd_cmd_valid_o <= '1' when state = ST_ISSUE_BURST and
                               fifo_wr_level_i <= to_unsigned(C_FIFO_DEPTH - G_BURST_WORDS,
                                                              fifo_wr_level_i'length)
                      else '0';
    rd_cmd_addr_o  <= std_logic_vector(addr_reg);
    fifo_wr_en_o   <= '1' when state = ST_WAIT_BURST and
                               rd_data_valid_i = '1' and
                               words_remaining > 0 and
                               fifo_wr_full_i = '0' else '0';
    fifo_wr_data_o <= rd_data_i;

    frame_ready_o      <= '1' when state = ST_WAIT_FRAME else '0';
    frame_read_done_o  <= frame_read_done_reg;
    busy_o             <= '0' when state = ST_WAIT_FRAME else '1';
    error_o            <= error_reg;
    addr_check_error_o <= addr_error_reg;
    read_ingress_crc_o <= ingress_crc;
    read_ingress_word_count_o <= ingress_words;
    burst_index_o      <= burst_count;

    process(clk, rst_n)
        variable free_words : integer;
        variable requested_pixels : natural;
    begin
        if rst_n = '0' then
            state <= ST_WAIT_FRAME;
            addr_reg <= unsigned(G_BASE_ADDR);
            addr_ref_reg <= unsigned(G_BASE_ADDR);
            words_remaining <= 0;
            burst_beats_left <= 0;
            timeout_count <= 0;
            burst_count <= (others => '0');
            ingress_words <= (others => '0');
            ingress_crc <= x"FFFFFFFF";
            error_reg <= '0';
            addr_error_reg <= '0';
            frame_read_done_reg <= '0';
        elsif rising_edge(clk) then
            frame_read_done_reg <= '0';
            if addr_reg /= addr_ref_reg then
                addr_error_reg <= '1';
                error_reg <= '1';
                state <= ST_ERROR;
            end if;

            if rd_data_valid_i = '1' and state /= ST_WAIT_BURST then
                error_reg <= '1';
                state <= ST_ERROR;
            else
                case state is
                    when ST_WAIT_FRAME =>
                        if frame_written_i = '1' then
                            if valid_pixel_count_i > to_unsigned(C_TOTAL_PIXELS, 32) then
                                error_reg <= '1';
                                state <= ST_ERROR;
                            else
                                requested_pixels := to_integer(valid_pixel_count_i);
                                words_remaining <= (requested_pixels + 1) / 2;
                                addr_reg <= unsigned(G_BASE_ADDR);
                                addr_ref_reg <= unsigned(G_BASE_ADDR);
                                addr_error_reg <= '0';
                                burst_count <= (others => '0');
                                ingress_words <= (others => '0');
                                ingress_crc <= x"FFFFFFFF";
                                timeout_count <= 0;
                                if requested_pixels = 0 then
                                    frame_read_done_reg <= '1';
                                    state <= ST_WAIT_SERIALIZER;
                                else
                                    state <= ST_ISSUE_BURST;
                                end if;
                            end if;
                        end if;

                    when ST_ISSUE_BURST =>
                        -- wr_level is conservative because the FIFO read pointer
                        -- crosses into this domain through a two-flop synchronizer.
                        free_words := C_FIFO_DEPTH - to_integer(fifo_wr_level);
                        if free_words >= G_BURST_WORDS and rd_cmd_ready_i = '1' then
                            burst_beats_left <= G_BURST_WORDS;
                            timeout_count <= 0;
                            state <= ST_WAIT_BURST;
                        elsif free_words >= G_BURST_WORDS then
                            if timeout_count = G_READ_TIMEOUT_CYCLES - 1 then
                                error_reg <= '1';
                                state <= ST_ERROR;
                            else
                                timeout_count <= timeout_count + 1;
                            end if;
                        end if;

                    when ST_WAIT_BURST =>
                        if rd_data_valid_i = '1' then
                            timeout_count <= 0;
                            if words_remaining > 0 then
                                if fifo_wr_full_i = '1' then
                                    -- The burst was reserved before command acceptance;
                                    -- full here indicates a FIFO/CDC contract violation.
                                    error_reg <= '1';
                                    state <= ST_ERROR;
                                else
                                    words_remaining <= words_remaining - 1;
                                    ingress_words <= ingress_words + 1;
                                    ingress_crc <= crc32_word(ingress_crc, rd_data_i);
                                end if;
                            end if;

                            if burst_beats_left = 1 then
                                burst_beats_left <= 0;
                                burst_count <= burst_count + 1;
                                addr_reg <= addr_reg +
                                    to_unsigned(G_BURST_ADDR_STRIDE, G_ADDR_WIDTH);
                                addr_ref_reg <= addr_ref_reg +
                                    to_unsigned(G_BURST_ADDR_STRIDE, G_ADDR_WIDTH);

                                if words_remaining > 0 and fifo_wr_full_i = '1' then
                                    error_reg <= '1';
                                    state <= ST_ERROR;
                                elsif words_remaining <= 1 then
                                    frame_read_done_reg <= '1';
                                    state <= ST_WAIT_SERIALIZER;
                                else
                                    state <= ST_ISSUE_BURST;
                                end if;
                            else
                                burst_beats_left <= burst_beats_left - 1;
                            end if;
                        elsif timeout_count = G_READ_TIMEOUT_CYCLES - 1 then
                            error_reg <= '1';
                            state <= ST_ERROR;
                        else
                            timeout_count <= timeout_count + 1;
                        end if;

                    when ST_WAIT_SERIALIZER =>
                        -- Do not accept/reuse the next frame buffer until the
                        -- pixel domain has accepted the final pixel of this frame.
                        if serializer_done_i = '1' then
                            state <= ST_WAIT_FRAME;
                        end if;

                    when ST_ERROR =>
                        state <= ST_ERROR;

                    when others =>
                        error_reg <= '1';
                        state <= ST_ERROR;
                end case;
            end if;
        end if;
    end process;
end architecture;
