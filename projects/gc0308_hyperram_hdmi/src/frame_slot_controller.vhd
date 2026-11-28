library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Four full-frame HyperRAM slots: DISPLAYING / READY / WRITING / FREE.
-- Address values are Gowin HyperRAM user-address units, not byte offsets.
entity frame_slot_controller is
    generic (G_ADDR_WIDTH : positive := 22; G_SLOT_COUNT : positive := 4;
             G_SLOT_SPAN : positive := 307200);
    port (
        clk : in std_logic; rst_n : in std_logic;
        capture_frame_start_i : in std_logic;
        writer_frame_done_i : in std_logic;
        display_frame_done_i : in std_logic;
        capture_enable_o : out std_logic;
        writer_start_o : out std_logic;
        writer_base_addr_o : out std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        reader_start_o : out std_logic;
        reader_base_addr_o : out std_logic_vector(G_ADDR_WIDTH-1 downto 0);
        display_valid_o : out std_logic; error_o : out std_logic
    );
end entity;

architecture rtl of frame_slot_controller is
    type slot_state_t is (FREE, WRITING, READY, DISPLAYING);
    type slot_array_t is array (0 to G_SLOT_COUNT-1) of slot_state_t;
    signal slots : slot_array_t := (others => FREE);
    signal writer_active : std_logic := '0';
    signal writer_slot : natural range 0 to G_SLOT_COUNT-1 := 0;
    signal display_slot : natural range 0 to G_SLOT_COUNT-1 := 0;
    signal display_valid : std_logic := '0';
    signal writer_start_reg, reader_start_reg : std_logic := '0';
    signal writer_base_reg, reader_base_reg : std_logic_vector(G_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal error_reg, free_exists : std_logic := '0';

    function slot_base(index : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(index*G_SLOT_SPAN, G_ADDR_WIDTH));
    end function;
begin
    assert G_SLOT_COUNT >= 3 report "At least three frame slots are required" severity failure;
    assert G_SLOT_COUNT*G_SLOT_SPAN < 2**G_ADDR_WIDTH report "Frame map exceeds user address space" severity failure;

    process(slots, writer_active)
        variable found : boolean;
    begin
        found := false;
        for i in 0 to G_SLOT_COUNT-1 loop
            if slots(i) = FREE then found := true; end if;
        end loop;
        if found and writer_active = '0' then free_exists <= '1'; else free_exists <= '0'; end if;
    end process;

    capture_enable_o <= free_exists;
    writer_start_o <= writer_start_reg;
    writer_base_addr_o <= writer_base_reg;
    reader_start_o <= reader_start_reg;
    reader_base_addr_o <= reader_base_reg;
    display_valid_o <= display_valid;
    error_o <= error_reg;

    process(clk, rst_n)
        variable sv : slot_array_t;
        variable wa : std_logic;
        variable ws, ds : natural range 0 to G_SLOT_COUNT-1;
        variable dv, found : boolean;
        variable chosen : natural range 0 to G_SLOT_COUNT-1;
    begin
        if rst_n = '0' then
            slots <= (others => FREE); writer_active <= '0'; writer_slot <= 0;
            display_slot <= 0; display_valid <= '0';
            writer_start_reg <= '0'; reader_start_reg <= '0';
            writer_base_reg <= (others => '0'); reader_base_reg <= (others => '0');
            error_reg <= '0';
        elsif rising_edge(clk) then
            sv := slots; wa := writer_active; ws := writer_slot;
            ds := display_slot; dv := (display_valid = '1');
            writer_start_reg <= '0'; reader_start_reg <= '0';

            if writer_frame_done_i = '1' and wa = '1' then
                sv(ws) := READY; wa := '0';
            end if;

            if not dv then
                found := false; chosen := 0;
                for i in 0 to G_SLOT_COUNT-1 loop
                    if sv(i) = READY and not found then found := true; chosen := i; end if;
                end loop;
                if found then
                    sv(chosen) := DISPLAYING; ds := chosen; dv := true;
                    reader_base_reg <= slot_base(chosen); reader_start_reg <= '1';
                end if;
            elsif display_frame_done_i = '1' then
                found := false; chosen := ds;
                for i in 0 to G_SLOT_COUNT-1 loop
                    if sv(i) = READY and not found then found := true; chosen := i; end if;
                end loop;
                if found then
                    sv(ds) := FREE; sv(chosen) := DISPLAYING; ds := chosen;
                else
                    -- No newer frame is ready: replay the current display slot.
                    chosen := ds;
                end if;
                reader_base_reg <= slot_base(chosen); reader_start_reg <= '1';
            end if;

            if capture_frame_start_i = '1' then
                found := false; chosen := 0;
                if wa = '0' then
                    for i in 0 to G_SLOT_COUNT-1 loop
                        if sv(i) = FREE and not found then found := true; chosen := i; end if;
                    end loop;
                end if;
                if found then
                    sv(chosen) := WRITING; ws := chosen; wa := '1';
                    writer_base_reg <= slot_base(chosen); writer_start_reg <= '1';
                else
                    error_reg <= '1';
                end if;
            end if;

            slots <= sv; writer_active <= wa; writer_slot <= ws;
            display_slot <= ds; if dv then display_valid <= '1'; else display_valid <= '0'; end if;
        end if;
    end process;
end architecture;
