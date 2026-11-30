library ieee;
use ieee.std_logic_1164.all;

-- VHDL equivalent of the generated Verilog instantiation template
-- camera_hdmi/src/video_frame_buffer/video_frame_buffer_tmp.v
--
-- This is an instantiation fragment, not a standalone design unit.
-- The Video_Frame_Buffer_Top implementation is a Gowin-generated IP core
-- and is intentionally not included in this translation.

component Video_Frame_Buffer_Top is
    port (
        I_rst_n, I_dma_clk : in std_logic;
        I_wr_halt, I_rd_halt : in std_logic_vector(0 downto 0);
        I_vin0_clk, I_vin0_vs_n, I_vin0_de : in std_logic;
        I_vin0_data : in std_logic_vector(15 downto 0);
        O_vin0_fifo_full : out std_logic;
        I_vout0_clk, I_vout0_vs_n, I_vout0_de : in std_logic;
        O_vout0_den : out std_logic;
        O_vout0_data : out std_logic_vector(15 downto 0);
        O_vout0_fifo_empty : out std_logic;
        O_cmd, O_cmd_en : out std_logic;
        O_addr : out std_logic_vector(21 downto 0);
        O_wr_data : out std_logic_vector(31 downto 0);
        O_data_mask : out std_logic_vector(3 downto 0);
        I_rd_data_valid : in std_logic;
        I_rd_data : in std_logic_vector(31 downto 0);
        I_init_calib : in std_logic
    );
end component;

your_instance_name : Video_Frame_Buffer_Top
    port map (
        I_rst_n => I_rst_n_i,
        I_dma_clk => I_dma_clk_i,
        I_wr_halt => I_wr_halt_i,
        I_rd_halt => I_rd_halt_i,
        I_vin0_clk => I_vin0_clk_i,
        I_vin0_vs_n => I_vin0_vs_n_i,
        I_vin0_de => I_vin0_de_i,
        I_vin0_data => I_vin0_data_i,
        O_vin0_fifo_full => O_vin0_fifo_full_o,
        I_vout0_clk => I_vout0_clk_i,
        I_vout0_vs_n => I_vout0_vs_n_i,
        I_vout0_de => I_vout0_de_i,
        O_vout0_den => O_vout0_den_o,
        O_vout0_data => O_vout0_data_o,
        O_vout0_fifo_empty => O_vout0_fifo_empty_o,
        O_cmd => O_cmd_o,
        O_cmd_en => O_cmd_en_o,
        O_addr => O_addr_o,
        O_wr_data => O_wr_data_o,
        O_data_mask => O_data_mask_o,
        I_rd_data_valid => I_rd_data_valid_i,
        I_rd_data => I_rd_data_i,
        I_init_calib => I_init_calib_i
    );
