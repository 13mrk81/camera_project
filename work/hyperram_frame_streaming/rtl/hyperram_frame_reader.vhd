library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Reads one complete RGB565 frame through the shared HyperRAM burst arbiter.
entity hyperram_frame_reader is
    generic (
        G_FRAME_WIDTH : positive := 640;
        G_FRAME_HEIGHT : positive := 480;
        G_ADDR_WIDTH : positive := 22;
        G_BURST_WORDS : positive := 8;
        G_BURST_ADDR_STRIDE : positive := 16;
        G_FIFO_ADDR_BITS : positive := 9;
        G_FIFO_SAFETY_MARGIN : positive := 16;
        G_READ_TIMEOUT_CYCLES : positive := 100000
    );
    port (
        clk : in std_logic; rst_n : in std_logic;
        frame_start_i : in std_logic;
        frame_base_addr_i : in std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        rd_cmd_valid_o : out std_logic; rd_cmd_ready_i : in std_logic;
        rd_cmd_addr_o : out std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        rd_data_i : in std_logic_vector(31 downto 0); rd_data_valid_i : in std_logic;
        fifo_wr_en_o : out std_logic; fifo_wr_data_o : out std_logic_vector(31 downto 0);
        fifo_wr_full_i : in std_logic;
        fifo_wr_level_i : in unsigned(G_FIFO_ADDR_BITS downto 0);
        frame_read_done_o : out std_logic; error_o : out std_logic;
        words_read_o : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of hyperram_frame_reader is
    constant C_FIFO_DEPTH : positive := 2**G_FIFO_ADDR_BITS;
    constant C_TOTAL_WORDS : positive := G_FRAME_WIDTH*G_FRAME_HEIGHT/2;
    constant C_TOTAL_BURSTS : positive := C_TOTAL_WORDS/G_BURST_WORDS;
    constant C_MAX_START_LEVEL : natural := C_FIFO_DEPTH-G_BURST_WORDS-G_FIFO_SAFETY_MARGIN;
    type state_t is (ST_WAIT_FRAME, ST_WAIT_FIFO_SPACE, ST_ISSUE_COMMAND,
                     ST_WAIT_BURST_DATA, ST_DONE, ST_ERROR);
    signal state : state_t := ST_WAIT_FRAME;
    signal addr_reg : unsigned(G_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal beat_count : natural range 0 to G_BURST_WORDS-1 := 0;
    signal burst_count : natural range 0 to C_TOTAL_BURSTS := 0;
    signal word_count : natural range 0 to C_TOTAL_WORDS := 0;
    signal timeout_count : natural range 0 to G_READ_TIMEOUT_CYCLES := 0;
    signal done_reg, error_reg, fifo_has_room : std_logic := '0';
begin
    assert (G_FRAME_WIDTH mod 2)=0 severity failure;
    assert (C_TOTAL_WORDS mod G_BURST_WORDS)=0 severity failure;
    assert C_FIFO_DEPTH > G_BURST_WORDS+G_FIFO_SAFETY_MARGIN severity failure;
    assert G_FIFO_SAFETY_MARGIN >= 4 severity failure;

    rd_cmd_valid_o <= '1' when state=ST_ISSUE_COMMAND else '0';
    rd_cmd_addr_o <= std_logic_vector(addr_reg);
    fifo_wr_en_o <= '1' when state=ST_WAIT_BURST_DATA and rd_data_valid_i='1' and fifo_wr_full_i='0' else '0';
    fifo_wr_data_o <= rd_data_i;
    frame_read_done_o <= done_reg;
    error_o <= error_reg;
    words_read_o <= to_unsigned(word_count, 32);

    process(clk, rst_n)
    begin
        if rst_n='0' then
            state<=ST_WAIT_FRAME; addr_reg<=(others=>'0'); beat_count<=0;
            burst_count<=0; word_count<=0; timeout_count<=0;
            done_reg<='0'; error_reg<='0'; fifo_has_room <= '0';
        elsif rising_edge(clk) then
            -- One cycle of guard is absorbed by the burst safety margin.
            -- Leave the request/response timeout out of FIFO backpressure.
            if fifo_wr_level_i <= to_unsigned(C_MAX_START_LEVEL, fifo_wr_level_i'length) then
                fifo_has_room <= '1';
            else
                fifo_has_room <= '0';
            end if;
            if frame_start_i='1' and state/=ST_WAIT_FRAME and state/=ST_DONE then
                error_reg<='1'; state<=ST_ERROR;
            elsif rd_data_valid_i='1' and state/=ST_WAIT_BURST_DATA then
                error_reg<='1'; state<=ST_ERROR;
            else
                case state is
                    when ST_WAIT_FRAME =>
                        if frame_start_i='1' then
                            addr_reg<=unsigned(frame_base_addr_i);
                            beat_count<=0; burst_count<=0; word_count<=0;
                            timeout_count<=0; done_reg<='0'; error_reg<='0';
                            state<=ST_WAIT_FIFO_SPACE;
                        end if;
                    when ST_WAIT_FIFO_SPACE =>
                        if fifo_has_room = '1' then
                            timeout_count <= 0;
                            state <= ST_ISSUE_COMMAND;
                        end if;
                    when ST_ISSUE_COMMAND =>
                        if rd_cmd_ready_i='1' then
                            beat_count<=0; timeout_count<=0; state<=ST_WAIT_BURST_DATA;
                        elsif timeout_count=G_READ_TIMEOUT_CYCLES-1 then
                            error_reg<='1'; state<=ST_ERROR;
                        else timeout_count<=timeout_count+1;
                        end if;
                    when ST_WAIT_BURST_DATA =>
                        if rd_data_valid_i='1' then
                            timeout_count<=0;
                            if fifo_wr_full_i='1' then error_reg<='1'; state<=ST_ERROR;
                            else
                                word_count<=word_count+1;
                                if beat_count=G_BURST_WORDS-1 then
                                    if burst_count=C_TOTAL_BURSTS-1 then
                                        done_reg<='1'; state<=ST_DONE;
                                    else
                                        burst_count<=burst_count+1;
                                        addr_reg<=addr_reg+to_unsigned(G_BURST_ADDR_STRIDE,G_ADDR_WIDTH);
                                        state<=ST_WAIT_FIFO_SPACE;
                                    end if;
                                else beat_count<=beat_count+1;
                                end if;
                            end if;
                        elsif timeout_count=G_READ_TIMEOUT_CYCLES-1 then
                            error_reg<='1'; state<=ST_ERROR;
                        else timeout_count<=timeout_count+1;
                        end if;
                    when ST_DONE =>
                        if frame_start_i='1' then
                            addr_reg<=unsigned(frame_base_addr_i);
                            beat_count<=0; burst_count<=0; word_count<=0;
                            timeout_count<=0; done_reg<='0'; error_reg<='0';
                            state<=ST_WAIT_FIFO_SPACE;
                        end if;
                    when ST_ERROR => state<=ST_ERROR;
                    when others => error_reg<='1'; state<=ST_ERROR;
                end case;
            end if;
        end if;
    end process;
end architecture;
