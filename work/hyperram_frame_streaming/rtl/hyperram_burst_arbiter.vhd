library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Single-owner scheduler for the generated Gowin HyperRAM user interface.
--
-- A request is accepted only when its ready output is asserted. Write requests
-- carry one complete burst (word 0 in bits 31:0); read requests return exactly
-- G_BURST_WORDS valid beats through rd_data_o/rd_data_valid_o.
--
-- The scheduler serializes complete read and write bursts. It does not issue a
-- write while read response beats are outstanding. The command cooldown is
-- counted independently of burst completion so the next command is not issued
-- before the configured minimum interval.
--
-- With the current BL32 IP, the intended configuration is:
--   G_BURST_WORDS = 8
--   G_CMD_INTERVAL_CYCLES = 21
--   G_READS_PER_WRITE = 2
--
-- The 2:1 read/write grant ratio reflects 60 Hz HDMI replay of 30 fps camera
-- frames. If one side is idle, the other side may use every available slot.
entity hyperram_burst_arbiter is
    generic (
        G_ADDR_WIDTH          : positive := 22;
        G_BURST_WORDS         : positive := 8;
        G_CMD_INTERVAL_CYCLES : positive := 21;
        G_READS_PER_WRITE     : positive := 2
    );
    port (
        clk                  : in  std_logic;
        rst_n                : in  std_logic;

        -- One complete write burst request.
        wr_req_i             : in  std_logic;
        wr_ready_o           : out std_logic;
        wr_addr_i            : in  std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        wr_data_i            : in  std_logic_vector(G_BURST_WORDS * 32 - 1 downto 0);

        -- One read burst request.
        rd_req_i             : in  std_logic;
        rd_ready_o           : out std_logic;
        rd_addr_i            : in  std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        rd_data_o            : out std_logic_vector(31 downto 0);
        rd_data_valid_o      : out std_logic;

        -- Direct connection to HyperRAM_Memory_Interface_Top.
        mem_addr_o           : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        mem_cmd_o            : out std_logic;
        mem_cmd_en_o         : out std_logic;
        mem_wr_data_o        : out std_logic_vector(31 downto 0);
        mem_rd_data_i        : in  std_logic_vector(31 downto 0);
        mem_rd_data_valid_i  : in  std_logic;

        busy_o               : out std_logic;
        error_o              : out std_logic
    );
end entity;

architecture rtl of hyperram_burst_arbiter is
    type state_t is (
        ST_IDLE,
        ST_WRITE_COMMAND,
        ST_WRITE_DATA,
        ST_READ_COMMAND,
        ST_READ_DATA,
        ST_ERROR
    );

    signal state             : state_t := ST_IDLE;
    signal transaction_addr  : std_logic_vector(G_ADDR_WIDTH - 1 downto 0) :=
                               (others => '0');
    signal write_burst_reg   : std_logic_vector(G_BURST_WORDS * 32 - 1 downto 0) :=
                               (others => '0');
    signal write_beat        : natural range 1 to G_BURST_WORDS - 1 := 1;
    signal read_beat         : natural range 0 to G_BURST_WORDS - 1 := 0;
    signal cooldown          : natural range 0 to G_CMD_INTERVAL_CYCLES - 1 := 0;
    signal reads_since_write : natural range 0 to G_READS_PER_WRITE := 0;
    signal error_reg         : std_logic := '0';
    signal read_data_reg     : std_logic_vector(31 downto 0) := (others => '0');
    signal read_valid_reg    : std_logic := '0';

    signal choose_read       : std_logic;
    signal choose_write      : std_logic;
    signal interface_ready  : std_logic;
begin
    assert G_BURST_WORDS >= 2
        report "HyperRAM burst must contain at least two 32-bit words"
        severity failure;

    assert G_CMD_INTERVAL_CYCLES >= 19
        report "BL32 HyperRAM command interval must be at least 19 usr_clk cycles"
        severity failure;

    assert G_READS_PER_WRITE >= 1
        report "Read/write grant ratio must be positive"
        severity failure;

    interface_ready <= '1' when (state = ST_IDLE) and (cooldown = 0) else '0';

    -- Weighted 2:1 read preference when both clients are continuously pending.
    -- A lone requester is never blocked by the ratio.
    choose_read <= '1' when
        (rd_req_i = '1') and
        ((wr_req_i = '0') or (reads_since_write < G_READS_PER_WRITE))
        else '0';

    choose_write <= '1' when
        (wr_req_i = '1') and
        ((rd_req_i = '0') or (reads_since_write >= G_READS_PER_WRITE))
        else '0';

    rd_ready_o <= interface_ready and choose_read;
    wr_ready_o <= interface_ready and choose_write;

    mem_addr_o <= transaction_addr;

    mem_cmd_en_o <= '1' when
        (state = ST_WRITE_COMMAND) or (state = ST_READ_COMMAND)
        else '0';

    mem_cmd_o <= '1' when state = ST_WRITE_COMMAND else '0';

    mem_wr_data_o <= write_burst_reg(31 downto 0);

    -- Pipeline the returned beat by one user clock. This also preserves a
    -- valid beat that coincides with the command-acceptance edge.
    rd_data_o       <= read_data_reg;
    rd_data_valid_o <= read_valid_reg;

    busy_o <= '0' when (state = ST_IDLE) and (cooldown = 0) else '1';
    error_o <= error_reg;

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            state             <= ST_IDLE;
            transaction_addr <= (others => '0');
            write_burst_reg  <= (others => '0');
            write_beat       <= 1;
            read_beat        <= 0;
            cooldown         <= 0;
            reads_since_write <= 0;
            error_reg        <= '0';
            read_data_reg    <= (others => '0');
            read_valid_reg   <= '0';
        elsif rising_edge(clk) then
            read_valid_reg <= '0';
            if (mem_rd_data_valid_i = '1') and
               ((state = ST_READ_COMMAND) or (state = ST_READ_DATA)) then
                read_data_reg  <= mem_rd_data_i;
                read_valid_reg <= '1';
            end if;

            -- Cooldown runs in parallel with the active burst. The next
            -- request can be accepted only after both the burst and interval
            -- have completed.
            if cooldown > 0 then
                cooldown <= cooldown - 1;
            end if;

            case state is
                when ST_IDLE =>
                    if interface_ready = '1' then
                        if (rd_req_i = '1') and (choose_read = '1') then
                            transaction_addr <= rd_addr_i;
                            read_beat <= 0;
                            cooldown <= G_CMD_INTERVAL_CYCLES - 1;
                            if reads_since_write < G_READS_PER_WRITE then
                                reads_since_write <= reads_since_write + 1;
                            end if;
                            state <= ST_READ_COMMAND;
                        elsif (wr_req_i = '1') and (choose_write = '1') then
                            transaction_addr <= wr_addr_i;
                            write_burst_reg <= wr_data_i;
                            write_beat <= 1;
                            reads_since_write <= 0;
                            cooldown <= G_CMD_INTERVAL_CYCLES - 1;
                            state <= ST_WRITE_COMMAND;
                        end if;
                    end if;

                when ST_WRITE_COMMAND =>
                    -- Word zero is presented together with the write command.
                    write_burst_reg <= x"00000000" &
                        write_burst_reg(G_BURST_WORDS * 32 - 1 downto 32);
                    state <= ST_WRITE_DATA;

                when ST_WRITE_DATA =>
                    write_burst_reg <= x"00000000" &
                        write_burst_reg(G_BURST_WORDS * 32 - 1 downto 32);
                    if write_beat = G_BURST_WORDS - 1 then
                        state <= ST_IDLE;
                    else
                        write_beat <= write_beat + 1;
                    end if;

                when ST_READ_COMMAND =>
                    -- A valid beat may coincide with command acceptance on
                    -- some generated-IP timing paths; count and pipeline it.
                    if mem_rd_data_valid_i = '1' then
                        read_beat <= 1;
                    else
                        read_beat <= 0;
                    end if;
                    state <= ST_READ_DATA;

                when ST_READ_DATA =>
                    if mem_rd_data_valid_i = '1' then
                        if read_beat = G_BURST_WORDS - 1 then
                            state <= ST_IDLE;
                        else
                            read_beat <= read_beat + 1;
                        end if;
                    end if;

                when ST_ERROR =>
                    state <= ST_ERROR;

                when others =>
                    error_reg <= '1';
                    state <= ST_ERROR;
            end case;

            -- A read-data-valid beat outside an outstanding read transaction
            -- indicates an unexpected/late response or a broken burst contract.
            if (mem_rd_data_valid_i = '1') and
               (state /= ST_READ_COMMAND) and (state /= ST_READ_DATA) then
                error_reg <= '1';
                state <= ST_ERROR;
            end if;
        end if;
    end process;
end architecture;
