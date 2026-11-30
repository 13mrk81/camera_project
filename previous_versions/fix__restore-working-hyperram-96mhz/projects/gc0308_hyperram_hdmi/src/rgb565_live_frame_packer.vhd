library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Continuous-frame RGB565 byte packer for the GC0308 DVP stream.
entity rgb565_live_frame_packer is
    generic (G_FRAME_WIDTH : positive := 640; G_FRAME_HEIGHT : positive := 480);
    port (
        cam_pclk          : in  std_logic;
        rst_n             : in  std_logic;
        frame_start_i     : in  std_logic;
        cam_byte_i        : in  std_logic_vector(7 downto 0);
        cam_byte_valid_i  : in  std_logic;
        cam_frame_done_i  : in  std_logic;
        cam_frame_error_i : in  std_logic;
        packed_word_o     : out std_logic_vector(31 downto 0);
        packed_valid_o    : out std_logic;
        capture_done_o    : out std_logic;
        capture_error_o   : out std_logic;
        byte_count_o      : out unsigned(31 downto 0);
        word_count_o      : out unsigned(31 downto 0)
    );
end entity;

architecture rtl of rgb565_live_frame_packer is
    constant C_TOTAL_BYTES : positive := G_FRAME_WIDTH * G_FRAME_HEIGHT * 2;
    constant C_TOTAL_WORDS : positive := C_TOTAL_BYTES / 4;
    signal active_reg : std_logic := '0';
    signal phase_reg : natural range 0 to 3 := 0;
    signal b0, b1, b2 : std_logic_vector(7 downto 0) := (others => '0');
    signal packed_reg : std_logic_vector(31 downto 0) := (others => '0');
    signal valid_reg, done_reg, error_reg : std_logic := '0';
    signal byte_count_reg, word_count_reg : unsigned(31 downto 0) := (others => '0');
begin
    assert (G_FRAME_WIDTH mod 2) = 0 severity failure;
    assert (C_TOTAL_BYTES mod 4) = 0 severity failure;

    process(cam_pclk, rst_n)
        variable bytes_v : unsigned(31 downto 0);
        variable words_v : unsigned(31 downto 0);
        variable phase_v : natural range 0 to 3;
    begin
        if rst_n = '0' then
            active_reg <= '0'; phase_reg <= 0;
            b0 <= (others => '0'); b1 <= (others => '0'); b2 <= (others => '0');
            packed_reg <= (others => '0'); valid_reg <= '0'; done_reg <= '0';
            error_reg <= '0'; byte_count_reg <= (others => '0');
            word_count_reg <= (others => '0');
        elsif rising_edge(cam_pclk) then
            valid_reg <= '0'; done_reg <= '0';
            bytes_v := byte_count_reg; words_v := word_count_reg; phase_v := phase_reg;

            if frame_start_i = '1' then
                active_reg <= '1'; phase_reg <= 0;
                byte_count_reg <= (others => '0'); word_count_reg <= (others => '0');
                error_reg <= '0'; bytes_v := (others => '0');
                words_v := (others => '0'); phase_v := 0;
            end if;

            if cam_frame_error_i = '1' then error_reg <= '1'; end if;

            if (active_reg = '1') and (cam_byte_valid_i = '1') then
                if bytes_v >= to_unsigned(C_TOTAL_BYTES, 32) then
                    error_reg <= '1';
                else
                    bytes_v := bytes_v + 1;
                    case phase_v is
                        when 0 => b0 <= cam_byte_i; phase_v := 1;
                        when 1 => b1 <= cam_byte_i; phase_v := 2;
                        when 2 => b2 <= cam_byte_i; phase_v := 3;
                        when 3 =>
                            packed_reg <= b0 & b1 & b2 & cam_byte_i;
                            valid_reg <= '1'; phase_v := 0;
                            words_v := words_v + 1;
                        when others => phase_v := 0; error_reg <= '1';
                    end case;
                end if;
            end if;

            byte_count_reg <= bytes_v; word_count_reg <= words_v; phase_reg <= phase_v;

            if (active_reg = '1') and (cam_frame_done_i = '1') then
                active_reg <= '0'; done_reg <= '1';
                if (bytes_v /= to_unsigned(C_TOTAL_BYTES, 32)) or
                   (words_v /= to_unsigned(C_TOTAL_WORDS, 32)) or
                   (phase_v /= 0) or (cam_frame_error_i = '1') then
                    error_reg <= '1';
                end if;
            end if;
        end if;
    end process;

    packed_word_o <= packed_reg; packed_valid_o <= valid_reg;
    capture_done_o <= done_reg; capture_error_o <= error_reg;
    byte_count_o <= byte_count_reg; word_count_o <= word_count_reg;
end architecture;
