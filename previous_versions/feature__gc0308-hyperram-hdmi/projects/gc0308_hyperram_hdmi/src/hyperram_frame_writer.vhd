library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Drains one complete camera frame from FIFO #1 and submits BL32 writes
-- through the single shared HyperRAM burst arbiter.
entity hyperram_frame_writer is
    generic (
        G_ADDR_WIDTH : positive := 22;
        G_TOTAL_WORDS : positive := 153600;
        G_BURST_WORDS : positive := 8;
        G_ADDR_STRIDE : positive := 16;
        G_TIMEOUT_CYCLES : positive := 100000
    );
    port (
        clk : in std_logic; rst_n : in std_logic; init_calib_i : in std_logic;
        start_i : in std_logic; base_addr_i : in std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        capture_done_i : in std_logic; capture_error_i : in std_logic;
        fifo_empty_i : in std_logic; fifo_rd_en_o : out std_logic;
        fifo_data_i : in std_logic_vector(31 downto 0); fifo_valid_i : in std_logic;
        arb_wr_req_o : out std_logic; arb_wr_ready_i : in std_logic;
        arb_wr_addr_o : out std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        arb_wr_data_o : out std_logic_vector(G_BURST_WORDS*32-1 downto 0);
        frame_done_o : out std_logic; busy_o : out std_logic;
        error_o : out std_logic; words_written_o : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of hyperram_frame_writer is
    type state_t is (ST_WAIT_INIT, ST_WAIT_START, ST_COLLECT, ST_WAIT_ARB,
                     ST_WAIT_CAPTURE_END, ST_ERROR);
    signal state : state_t := ST_WAIT_INIT;
    signal burst_data : std_logic_vector(G_BURST_WORDS*32-1 downto 0) := (others => '0');
    signal load_count : natural range 0 to G_BURST_WORDS := 0;
    signal read_pending, capture_seen, start_pending : std_logic := '0';
    signal address_reg : unsigned(G_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal words_written : natural range 0 to G_TOTAL_WORDS := 0;
    signal timeout_count : natural range 0 to G_TIMEOUT_CYCLES := 0;
    signal done_reg, error_reg : std_logic := '0';
    signal fifo_rd_en : std_logic;
begin
    assert (G_TOTAL_WORDS mod G_BURST_WORDS) = 0 severity failure;
    assert G_BURST_WORDS = 8 report "Writer currently targets BL32 (8 x 32-bit words)" severity failure;

    fifo_rd_en <= '1' when state = ST_COLLECT and load_count < G_BURST_WORDS and
                   read_pending = '0' and fifo_empty_i = '0' else '0';
    fifo_rd_en_o <= fifo_rd_en;
    arb_wr_req_o <= '1' when state = ST_WAIT_ARB else '0';
    arb_wr_addr_o <= std_logic_vector(address_reg);
    arb_wr_data_o <= burst_data;
    frame_done_o <= done_reg;
    busy_o <= '0' when state = ST_WAIT_START else '1';
    error_o <= error_reg;
    words_written_o <= to_unsigned(words_written, 32);

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            state <= ST_WAIT_INIT; burst_data <= (others => '0');
            load_count <= 0; read_pending <= '0'; address_reg <= (others => '0');
            words_written <= 0; capture_seen <= '0'; timeout_count <= 0;
            done_reg <= '0'; error_reg <= '0'; start_pending <= '0';
        elsif rising_edge(clk) then
            done_reg <= '0';
            if start_i = '1' then start_pending <= '1'; end if;
            if capture_done_i = '1' then capture_seen <= '1'; end if;

            if capture_error_i = '1' then
                error_reg <= '1'; state <= ST_ERROR;
            else
                case state is
                    when ST_WAIT_INIT =>
                        if init_calib_i = '1' then state <= ST_WAIT_START; end if;
                    when ST_WAIT_START =>
                        if start_pending = '1' or start_i = '1' then
                            address_reg <= unsigned(base_addr_i);
                            words_written <= 0; load_count <= 0; read_pending <= '0';
                            capture_seen <= '0'; timeout_count <= 0; error_reg <= '0';
                            start_pending <= '0'; state <= ST_COLLECT;
                        end if;
                    when ST_COLLECT =>
                        if fifo_rd_en = '1' then read_pending <= '1'; end if;
                        if fifo_valid_i = '1' then
                            if read_pending = '0' then
                                error_reg <= '1'; state <= ST_ERROR;
                            else
                                burst_data(load_count*32+31 downto load_count*32) <= fifo_data_i;
                                read_pending <= '0';
                                if load_count = G_BURST_WORDS-1 then
                                    load_count <= G_BURST_WORDS;
                                    timeout_count <= 0; state <= ST_WAIT_ARB;
                                else
                                    load_count <= load_count + 1;
                                end if;
                            end if;
                        elsif capture_seen = '1' and fifo_empty_i = '1' and
                              read_pending = '0' and load_count < G_BURST_WORDS then
                            if timeout_count = G_TIMEOUT_CYCLES-1 then
                                error_reg <= '1'; state <= ST_ERROR;
                            else timeout_count <= timeout_count + 1;
                            end if;
                        end if;
                    when ST_WAIT_ARB =>
                        if arb_wr_ready_i = '1' then
                            words_written <= words_written + G_BURST_WORDS;
                            if words_written = G_TOTAL_WORDS-G_BURST_WORDS then
                                timeout_count <= 0; state <= ST_WAIT_CAPTURE_END;
                            else
                                address_reg <= address_reg + to_unsigned(G_ADDR_STRIDE, G_ADDR_WIDTH);
                                load_count <= 0; state <= ST_COLLECT;
                            end if;
                        end if;
                    when ST_WAIT_CAPTURE_END =>
                        if capture_seen = '1' or capture_done_i = '1' then
                            done_reg <= '1'; state <= ST_WAIT_START;
                        elsif timeout_count = G_TIMEOUT_CYCLES-1 then
                            error_reg <= '1'; state <= ST_ERROR;
                        else timeout_count <= timeout_count + 1;
                        end if;
                    when ST_ERROR => state <= ST_ERROR;
                    when others => error_reg <= '1'; state <= ST_ERROR;
                end case;
            end if;
        end if;
    end process;
end architecture;
