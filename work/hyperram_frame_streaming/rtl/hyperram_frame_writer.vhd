library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Fill eight-word BL32 requests from the registered FIFO read port. At DVP
-- frame end, write zeros for the missing tail of an interrupted capture.
entity hyperram_frame_writer is
    generic (
        G_FRAME_WORDS : positive := 153600;
        G_ADDR_WIDTH  : positive := 22;
        G_REQUIRE_COMPLETE : boolean := false
    );
    port (
        clk, rst_n       : in  std_logic;
        start_i          : in  std_logic;
        base_i           : in  std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        capture_end_i    : in  std_logic;
        capture_bad_i    : in  std_logic;
        fifo_empty_i     : in  std_logic;
        fifo_data_i      : in  std_logic_vector(31 downto 0);
        fifo_valid_i     : in  std_logic;
        fifo_read_o      : out std_logic;
        request_o        : out std_logic;
        request_ready_i  : in  std_logic;
        address_o        : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        burst_o          : out std_logic_vector(255 downto 0);
        arb_busy_i       : in  std_logic;
        frame_done_o     : out std_logic;
        truncated_o      : out std_logic;
        frame_rejected_o : out std_logic
    );
end entity;

architecture rtl of hyperram_frame_writer is
    constant C_BURST_WORDS : positive := 8;
    constant C_BURST_COUNT : positive := G_FRAME_WORDS / C_BURST_WORDS;
    type state_t is (IDLE, COLLECT, REQUEST_BURST, FINISH, DISCARD);
    signal state : state_t := IDLE;
    signal address : unsigned(G_ADDR_WIDTH - 1 downto 0) := (others => '0');
    signal burst : std_logic_vector(255 downto 0) := (others => '0');
    signal used : natural range 0 to C_BURST_WORDS - 1 := 0;
    signal burst_index : natural range 0 to C_BURST_COUNT - 1 := 0;
    signal capture_ended, capture_bad, truncated : std_logic := '0';
    signal padding : std_logic;
begin
    assert G_FRAME_WORDS mod C_BURST_WORDS = 0 severity failure;

    -- fifo_valid_i represents the read already launched. Only reserve room
    -- for a further read if that pending word leaves another position.
    fifo_read_o <= '1' when fifo_empty_i = '0' and
        (state = DISCARD or (state = COLLECT and
        (used < C_BURST_WORDS - 1 or fifo_valid_i = '0'))) else '0';
    padding <= '1' when capture_ended = '1' and fifo_empty_i = '1'
                         and fifo_valid_i = '0' else '0';

    request_o <= '1' when state = REQUEST_BURST else '0';
    address_o <= std_logic_vector(address);
    burst_o <= burst;

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            state <= IDLE;
            address <= (others => '0');
            burst <= (others => '0');
            used <= 0;
            burst_index <= 0;
            capture_ended <= '0';
            capture_bad <= '0';
            truncated <= '0';
            frame_done_o <= '0';
            truncated_o <= '0';
            frame_rejected_o <= '0';
        elsif rising_edge(clk) then
            frame_done_o <= '0';
            truncated_o <= '0';
            frame_rejected_o <= '0';
            if capture_end_i = '1' then
                capture_ended <= '1';
                capture_bad <= capture_bad_i;
            end if;

            case state is
                when IDLE =>
                    if start_i = '1' then
                        address <= unsigned(base_i);
                        used <= 0;
                        burst_index <= 0;
                        capture_ended <= '0';
                        capture_bad <= '0';
                        truncated <= '0';
                        state <= COLLECT;
                    end if;

                when COLLECT =>
                    if G_REQUIRE_COMPLETE and capture_ended = '1' and
                       (capture_bad = '1' or padding = '1') then
                        state <= DISCARD;
                    elsif fifo_valid_i = '1' or padding = '1' then
                        if fifo_valid_i = '1' then
                            burst <= fifo_data_i & burst(255 downto 32);
                        else
                            burst <= x"00000000" & burst(255 downto 32);
                            truncated <= '1';
                        end if;
                        if used = C_BURST_WORDS - 1 then
                            state <= REQUEST_BURST;
                        else
                            used <= used + 1;
                        end if;
                    end if;

                when REQUEST_BURST =>
                    if request_ready_i = '1' then
                        if burst_index = C_BURST_COUNT - 1 then
                            state <= FINISH;
                        else
                            address <= address + 16;
                            burst_index <= burst_index + 1;
                            used <= 0;
                            state <= COLLECT;
                        end if;
                    end if;

                when FINISH =>
                    -- Publish only after capture and the last physical command
                    -- window complete. No reader can observe a slot in flight.
                    if capture_ended = '1' and arb_busy_i = '0' then
                        frame_done_o <= '1';
                        truncated_o <= truncated;
                        if G_REQUIRE_COMPLETE then
                            frame_rejected_o <= capture_bad;
                        end if;
                        state <= IDLE;
                    end if;

                when DISCARD =>
                    -- An incomplete camera frame cannot become a display slot.
                    -- Retire any accepted burst and drain the rejected frame's FIFO.
                    if fifo_empty_i = '1' and fifo_valid_i = '0' and arb_busy_i = '0' then
                        frame_done_o <= '1';
                        frame_rejected_o <= '1';
                        state <= IDLE;
                    end if;
            end case;
        end if;
    end process;
end architecture;
