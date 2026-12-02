library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Allocate and consume slots in ring order. Keep the display slot until a
-- new committed slot can replace it between raster scans.
entity frame_slot_controller is
    generic (
        G_ADDR_WIDTH : positive := 22;
        G_SLOTS      : positive := 4;
        G_SLOT_SPAN  : positive := 307200
    );
    port (
        clk, rst_n           : in  std_logic;
        capture_start_i      : in  std_logic;
        writer_done_i        : in  std_logic;
        writer_rejected_i    : in  std_logic;
        replay_done_i        : in  std_logic;
        prepare_i            : in  std_logic;
        capture_enable_o     : out std_logic;
        writer_start_o       : out std_logic;
        writer_base_o        : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        reader_start_o       : out std_logic;
        reader_base_o        : out std_logic_vector(G_ADDR_WIDTH - 1 downto 0);
        fault_o              : out std_logic
    );
end entity;

architecture rtl of frame_slot_controller is
    type slot_state_t is (FREE, WRITING, READY, DISPLAYING);
    subtype index_t is natural range 0 to G_SLOTS - 1;
    type slots_t is array (index_t) of slot_state_t;
    type bases_t is array (index_t) of std_logic_vector(G_ADDR_WIDTH - 1 downto 0);

    function slot_bases return bases_t is
        variable bases : bases_t;
    begin
        for slot in index_t loop
            bases(slot) := std_logic_vector(to_unsigned(slot * G_SLOT_SPAN, G_ADDR_WIDTH));
        end loop;
        return bases;
    end function;

    constant C_BASE : bases_t := slot_bases;
    signal slots : slots_t := (others => FREE);
    signal next_write, next_read, display_slot : index_t := 0;
    signal has_display, replay_in_flight : std_logic := '0';
begin
    assert G_SLOTS >= 3 severity failure;
    assert G_SLOTS * G_SLOT_SPAN <= 2 ** G_ADDR_WIDTH severity failure;

    capture_enable_o <= '1' when slots(next_write) = FREE else '0';

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            slots <= (others => FREE);
            next_write <= 0;
            next_read <= 0;
            display_slot <= 0;
            has_display <= '0';
            replay_in_flight <= '0';
            writer_start_o <= '0';
            reader_start_o <= '0';
            writer_base_o <= (others => '0');
            reader_base_o <= (others => '0');
            fault_o <= '0';
        elsif rising_edge(clk) then
            writer_start_o <= '0';
            reader_start_o <= '0';

            if capture_start_i = '1' then
                if slots(next_write) = FREE then
                    slots(next_write) <= WRITING;
                    writer_base_o <= C_BASE(next_write);
                    writer_start_o <= '1';
                else
                    fault_o <= '1';
                end if;
            end if;

            if writer_done_i = '1' then
                if slots(next_write) = WRITING then
                    if writer_rejected_i = '1' then
                        slots(next_write) <= FREE;
                    else
                        slots(next_write) <= READY;
                        next_write <= (next_write + 1) mod G_SLOTS;
                    end if;
                else
                    fault_o <= '1';
                end if;
            end if;

            if replay_done_i = '1' then
                replay_in_flight <= '0';
            end if;
            if prepare_i = '1' and (replay_in_flight = '0' or replay_done_i = '1') then
                if slots(next_read) = READY then
                    if has_display = '1' then
                        slots(display_slot) <= FREE;
                    end if;
                    slots(next_read) <= DISPLAYING;
                    has_display <= '1';
                    display_slot <= next_read;
                    reader_base_o <= C_BASE(next_read);
                    reader_start_o <= '1';
                    replay_in_flight <= '1';
                    next_read <= (next_read + 1) mod G_SLOTS;
                elsif has_display = '1' then
                    reader_base_o <= C_BASE(display_slot);
                    reader_start_o <= '1';
                    replay_in_flight <= '1';
                end if;
            end if;
        end if;
    end process;
end architecture;
