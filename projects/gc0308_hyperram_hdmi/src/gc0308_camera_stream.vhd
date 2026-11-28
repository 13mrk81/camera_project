library ieee;
use ieee.std_logic_1164.all;

-- Fixed-configuration wrapper for the Verilog video top.
entity gc0308_camera_stream is
    port (
        clk24              : in  std_logic;
        clkcam             : out std_logic;
        rst_n               : in  std_logic;
        rst_trigger         : in  std_logic;
        cam_sda             : inout std_logic;
        cam_scl             : inout std_logic;
        cam_pclk            : in  std_logic;
        cam_vsync           : in  std_logic;
        cam_hsync           : in  std_logic;
        cam_pix_data        : in  std_logic_vector(7 downto 0);
        frame_byte_o        : out std_logic_vector(7 downto 0);
        frame_byte_valid_o  : out std_logic;
        frame_done_o        : out std_logic;
        frame_error_o       : out std_logic;
        config_done_o       : out std_logic;
        config_pass_o       : out std_logic;
        line_count_o        : out std_logic_vector(9 downto 0);
        line_byte_count_o   : out std_logic_vector(10 downto 0)
    );
end entity;

architecture rtl of gc0308_camera_stream is
begin
    u_camera_interface : entity work.camera_interface
        generic map (
            G_CLK_FREQ_HZ         => 23_203_125,
            G_I2C_DEVICE_ADDR     => "0100001",
            G_FRAME_WIDTH        => 640,
            G_FRAME_HEIGHT       => 480,
            G_CONTINUOUS_CAPTURE => true
        )
        port map (
            clk24              => clk24,
            clkcam             => clkcam,
            rst_n               => rst_n,
            rst_trigger         => rst_trigger,
            cam_sda             => cam_sda,
            cam_scl             => cam_scl,
            cam_pclk            => cam_pclk,
            cam_vsync           => cam_vsync,
            cam_hsync           => cam_hsync,
            cam_pix_data        => cam_pix_data,
            frame_byte_o        => frame_byte_o,
            frame_byte_valid_o  => frame_byte_valid_o,
            frame_done_o        => frame_done_o,
            frame_error_o       => frame_error_o,
            config_done_o       => config_done_o,
            config_pass_o       => config_pass_o,
            line_count_o        => line_count_o,
            line_byte_count_o   => line_byte_count_o
        );
end architecture;
