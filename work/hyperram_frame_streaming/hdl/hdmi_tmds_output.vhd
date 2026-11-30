library ieee;
use ieee.std_logic_1164.all;

-- Tang Nano 4K physical HDMI output stage.
-- Converts three 10-bit parallel TMDS symbols to serialized differential lanes.
-- The pixel clock and its phase-related 5x clock must be supplied by the PLL/CLKDIV
-- chain in the top-level design.

entity hdmi_tmds_output is
    port (
        pixel_clk_i       : in  std_logic;
        pixel_clk_5x_i    : in  std_logic;
        resetn_i          : in  std_logic;
        tmds_red_i        : in  std_logic_vector(9 downto 0);
        tmds_green_i      : in  std_logic_vector(9 downto 0);
        tmds_blue_i       : in  std_logic_vector(9 downto 0);
        tmds_clk_p_o      : out std_logic;
        tmds_clk_n_o      : out std_logic;
        tmds_data_p_o     : out std_logic_vector(2 downto 0);
        tmds_data_n_o     : out std_logic_vector(2 downto 0)
    );
end entity;

architecture gowin of hdmi_tmds_output is
    component OSER10 is
        generic (
            GSREN : string := "false";
            LSREN : string := "true"
        );
        port (
            Q     : out std_logic;
            D0    : in  std_logic;
            D1    : in  std_logic;
            D2    : in  std_logic;
            D3    : in  std_logic;
            D4    : in  std_logic;
            D5    : in  std_logic;
            D6    : in  std_logic;
            D7    : in  std_logic;
            D8    : in  std_logic;
            D9    : in  std_logic;
            FCLK  : in  std_logic;
            PCLK  : in  std_logic;
            RESET : in  std_logic
        );
    end component;

    component TLVDS_OBUF is
        port (
            I  : in  std_logic;
            O  : out std_logic;
            OB : out std_logic
        );
    end component;

    signal serial_blue  : std_logic;
    signal serial_green : std_logic;
    signal serial_red   : std_logic;
    signal serial_clock : std_logic;
begin
    -- OSER10 transmits D0 first. All four serializers share the same clocks.
    u_oser_blue : OSER10
        generic map (GSREN => "false", LSREN => "true")
        port map (
            Q => serial_blue,
            D0 => tmds_blue_i(0), D1 => tmds_blue_i(1),
            D2 => tmds_blue_i(2), D3 => tmds_blue_i(3),
            D4 => tmds_blue_i(4), D5 => tmds_blue_i(5),
            D6 => tmds_blue_i(6), D7 => tmds_blue_i(7),
            D8 => tmds_blue_i(8), D9 => tmds_blue_i(9),
            FCLK => pixel_clk_5x_i, PCLK => pixel_clk_i,
            RESET => not resetn_i
        );

    u_oser_green : OSER10
        generic map (GSREN => "false", LSREN => "true")
        port map (
            Q => serial_green,
            D0 => tmds_green_i(0), D1 => tmds_green_i(1),
            D2 => tmds_green_i(2), D3 => tmds_green_i(3),
            D4 => tmds_green_i(4), D5 => tmds_green_i(5),
            D6 => tmds_green_i(6), D7 => tmds_green_i(7),
            D8 => tmds_green_i(8), D9 => tmds_green_i(9),
            FCLK => pixel_clk_5x_i, PCLK => pixel_clk_i,
            RESET => not resetn_i
        );

    u_oser_red : OSER10
        generic map (GSREN => "false", LSREN => "true")
        port map (
            Q => serial_red,
            D0 => tmds_red_i(0), D1 => tmds_red_i(1),
            D2 => tmds_red_i(2), D3 => tmds_red_i(3),
            D4 => tmds_red_i(4), D5 => tmds_red_i(5),
            D6 => tmds_red_i(6), D7 => tmds_red_i(7),
            D8 => tmds_red_i(8), D9 => tmds_red_i(9),
            FCLK => pixel_clk_5x_i, PCLK => pixel_clk_i,
            RESET => not resetn_i
        );

    -- TMDS clock lane: five high bits followed by five low bits.
    u_oser_clock : OSER10
        generic map (GSREN => "false", LSREN => "true")
        port map (
            Q => serial_clock,
            D0 => '1', D1 => '1', D2 => '1', D3 => '1', D4 => '1',
            D5 => '0', D6 => '0', D7 => '0', D8 => '0', D9 => '0',
            FCLK => pixel_clk_5x_i, PCLK => pixel_clk_i,
            RESET => not resetn_i
        );

    -- Tang Nano 4K lane assignment follows the Sipeed reference design:
    -- lane 0 = blue, lane 1 = green, lane 2 = red, lane 3 = TMDS clock.
    u_obuf_blue : TLVDS_OBUF
        port map (I => serial_blue, O => tmds_data_p_o(0), OB => tmds_data_n_o(0));

    u_obuf_green : TLVDS_OBUF
        port map (I => serial_green, O => tmds_data_p_o(1), OB => tmds_data_n_o(1));

    u_obuf_red : TLVDS_OBUF
        port map (I => serial_red, O => tmds_data_p_o(2), OB => tmds_data_n_o(2));

    u_obuf_clock : TLVDS_OBUF
        port map (I => serial_clock, O => tmds_clk_p_o, OB => tmds_clk_n_o);
end architecture;
