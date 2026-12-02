library ieee;
use ieee.std_logic_1164.all;

-- Common capture boundary for the synthetic source and the GC0308 DVP.
-- Reserve capture at VSYNC. Carry complete RGB565 pairs to the input FIFO.
-- After the first invalid line, byte or FIFO overflow, keep the prefix only.
entity gc0308_dvp_capture is
    generic (
        G_WIDTH  : positive := 640;
        G_HEIGHT : positive := 480
    );
    port (
        pclk, rst_n      : in  std_logic;
        enable_i        : in  std_logic;
        vsync_i, href_i  : in  std_logic;
        data_i          : in  std_logic_vector(7 downto 0);
        fifo_full_i     : in  std_logic;
        fifo_write_o    : out std_logic;
        fifo_data_o     : out std_logic_vector(31 downto 0);
        frame_start_o   : out std_logic;
        frame_end_o     : out std_logic;
        frame_bad_o     : out std_logic;
        frame_skipped_o : out std_logic;
        overflow_o      : out std_logic;
        malformed_o     : out std_logic
    );
end entity;

architecture rtl of gc0308_dvp_capture is
    constant C_LINE_BYTES : positive := G_WIDTH * 2;
    signal previous_vsync, previous_href : std_logic := '0';
    signal active, storing, saw_inactive : std_logic := '0';
    signal line_bytes : natural range 0 to C_LINE_BYTES := 0;
    signal lines      : natural range 0 to G_HEIGHT := 0;
    signal byte_phase : natural range 0 to 3 := 0;
    signal prefix     : std_logic_vector(23 downto 0) := (others => '0');
begin
    assert G_WIDTH mod 2 = 0 severity failure;

    -- GC0308 gives the high byte of each RGB565 pixel first. Keep
    -- wire order: [31:16] is the left pixel, [15:0] is the right pixel.
    fifo_data_o <= prefix & data_i;
    fifo_write_o <= '1' when active = '1' and storing = '1' and vsync_i = '1'
        and href_i = '1' and lines < G_HEIGHT and line_bytes < C_LINE_BYTES
        and byte_phase = 3 and fifo_full_i = '0' else '0';

    process(pclk, rst_n)
    begin
        if rst_n = '0' then
            previous_vsync <= '0';
            previous_href <= '0';
            active <= '0';
            storing <= '0';
            saw_inactive <= '0';
            line_bytes <= 0;
            lines <= 0;
            byte_phase <= 0;
            prefix <= (others => '0');
            frame_start_o <= '0';
            frame_end_o <= '0';
            frame_bad_o <= '0';
            frame_skipped_o <= '0';
            overflow_o <= '0';
            malformed_o <= '0';
        elsif rising_edge(pclk) then
            previous_vsync <= vsync_i;
            previous_href <= href_i;
            frame_start_o <= '0';
            frame_end_o <= '0';
            frame_bad_o <= '0';
            frame_skipped_o <= '0';

            if vsync_i = '0' then
                saw_inactive <= '1';
                if active = '1' then
                    frame_end_o <= '1';
                    if lines /= G_HEIGHT or previous_href = '1' then
                        malformed_o <= '1';
                        frame_bad_o <= '1';
                    elsif storing = '0' then
                        frame_bad_o <= '1';
                    end if;
                end if;
                active <= '0';
                storing <= '0';
            elsif previous_vsync = '0' and saw_inactive = '1' then
                if enable_i = '1' then
                    active <= '1';
                    storing <= not href_i;
                    frame_start_o <= '1';
                    if href_i = '1' then
                        malformed_o <= '1';
                    end if;
                    lines <= 0;
                    line_bytes <= 0;
                    byte_phase <= 0;
                else
                    frame_skipped_o <= '1';
                end if;
            elsif active = '1' then
                if href_i = '1' then
                    if lines = G_HEIGHT or line_bytes = C_LINE_BYTES then
                        malformed_o <= '1';
                        storing <= '0';
                    else
                        line_bytes <= line_bytes + 1;
                        if storing = '1' then
                            case byte_phase is
                                when 0 => prefix(23 downto 16) <= data_i;
                                when 1 => prefix(15 downto 8) <= data_i;
                                when 2 => prefix(7 downto 0) <= data_i;
                                when 3 =>
                                    if fifo_full_i = '1' then
                                        overflow_o <= '1';
                                        storing <= '0';
                                    end if;
                            end case;
                            byte_phase <= (byte_phase + 1) mod 4;
                        end if;
                    end if;
                elsif previous_href = '1' then
                    if line_bytes /= C_LINE_BYTES then
                        malformed_o <= '1';
                        storing <= '0';
                    end if;
                    if lines < G_HEIGHT then
                        lines <= lines + 1;
                    end if;
                    line_bytes <= 0;
                end if;
            end if;
        end if;
    end process;
end architecture;
