create_clock -name board_27 -period 37.037037 [get_ports {clk27}]

# Describe every stage of the PLL cascade with the actual division ratios.
create_generated_clock -name serial_126 -source [get_ports {clk27}] -master_clock board_27 -multiply_by 14 -divide_by 3 [get_pins {u_video_pll/pllvr_inst/CLKOUT}]
create_generated_clock -name pll_link_42 -source [get_ports {clk27}] -master_clock board_27 -multiply_by 14 -divide_by 9 [get_pins {u_video_pll/pllvr_inst/CLKOUTD3}]
create_generated_clock -name memory_96 -source [get_pins {u_video_pll/pllvr_inst/CLKOUTD3}] -master_clock pll_link_42 -multiply_by 16 -divide_by 7 [get_pins {u_memory_pll/pllvr_inst/CLKOUT}]
create_generated_clock -name source_24 -source [get_pins {u_memory_pll/pllvr_inst/CLKOUT}] -master_clock memory_96 -divide_by 4 [get_pins {u_memory_pll/pllvr_inst/CLKOUTD}]
create_generated_clock -name pixel_25_2 -source [get_pins {u_video_pll/pllvr_inst/CLKOUT}] -master_clock serial_126 -divide_by 5 [get_pins {u_divide_pixel/clkdiv_inst/CLKOUT}]
create_generated_clock -name memory_user_48 -source [get_pins {u_memory_pll/pllvr_inst/CLKOUT}] -master_clock memory_96 -divide_by 2 [get_pins {u_hyperram/u_hpram_top/clkdiv_s0/CLKOUT}]

# Budget the returned clock at up to 48 MHz. Data and both sync pins use
# one registered input stage. The input-delay budget allows 0..6 ns after
# the sensor's falling PCLK edge including adapter skew.
create_clock -name camera_pclk -period 20.833333 [get_ports {cam_pclk}]
set_input_delay -clock camera_pclk -clock_fall -max 6 [get_ports {cam_data[*] cam_vsync cam_href}]
set_input_delay -clock camera_pclk -clock_fall -min 0 [get_ports {cam_data[*] cam_vsync cam_href}]

# Forward / reverse Gray pointers, sparse pulse CDC and synchronized status.
set_max_delay -from [get_clocks {camera_pclk}] -to [get_clocks {memory_user_48}] 16
set_max_delay -from [get_clocks {memory_user_48}] -to [get_clocks {camera_pclk}] 16
set_max_delay -from [get_clocks {memory_user_48}] -to [get_clocks {pixel_25_2}] 16
set_max_delay -from [get_clocks {pixel_25_2}] -to [get_clocks {memory_user_48}] 16
set_max_delay -from [get_clocks {camera_pclk}] -to [get_clocks {pixel_25_2}] 16
set_max_delay -from [get_clocks {source_24}] -to [get_clocks {pixel_25_2}] 16
set_false_path -hold -from [get_clocks {camera_pclk}] -to [get_clocks {memory_user_48}]
set_false_path -hold -from [get_clocks {memory_user_48}] -to [get_clocks {camera_pclk}]
set_false_path -hold -from [get_clocks {memory_user_48}] -to [get_clocks {pixel_25_2}]
set_false_path -hold -from [get_clocks {pixel_25_2}] -to [get_clocks {memory_user_48}]
set_false_path -hold -from [get_clocks {camera_pclk}] -to [get_clocks {pixel_25_2}]
set_false_path -hold -from [get_clocks {source_24}] -to [get_clocks {pixel_25_2}]

# An independent low-rate monitor samples only the sync pins.
set_max_delay -from [get_ports {cam_vsync cam_href}] -to [get_regs {u_camera/sync_*_0*}] 16
set_false_path -hold -from [get_ports {cam_vsync cam_href}] -to [get_regs {u_camera/sync_*_0*}]

# These are the asynchronous assertion pins of the reset synchronizers.
# Release to the functional registers is timed from each local clock.
set_false_path -to [get_pins {u_memory_reset/stages_*/CLEAR u_source_reset/stages_*/CLEAR}]

# Include design-wide timing as well as dedicated reports for DVP.
report_timing -setup -max_paths 25
report_timing -hold -max_paths 25

# Include the source-synchronous pad-to-register paths in the timing report.
report_timing -setup -from [get_ports {cam_data[*] cam_vsync cam_href}] -to_clock [get_clocks {camera_pclk}] -max_paths 10
report_timing -hold -from [get_ports {cam_data[*] cam_vsync cam_href}] -to_clock [get_clocks {camera_pclk}] -max_paths 10
