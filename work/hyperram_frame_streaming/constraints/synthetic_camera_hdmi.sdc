create_clock -name board_27 -period 37.037037 [get_ports {clk27}]

# Describe every stage of the PLL cascade with the actual division ratios.
create_generated_clock -name serial_126 -source [get_ports {clk27}] -master_clock board_27 -multiply_by 14 -divide_by 3 [get_pins {u_video_pll/pllvr_inst/CLKOUT}]
create_generated_clock -name pll_link_42 -source [get_ports {clk27}] -master_clock board_27 -multiply_by 14 -divide_by 9 [get_pins {u_video_pll/pllvr_inst/CLKOUTD3}]
create_generated_clock -name memory_96 -source [get_pins {u_video_pll/pllvr_inst/CLKOUTD3}] -master_clock pll_link_42 -multiply_by 16 -divide_by 7 [get_pins {u_memory_pll/pllvr_inst/CLKOUT}]
create_generated_clock -name source_24 -source [get_pins {u_memory_pll/pllvr_inst/CLKOUT}] -master_clock memory_96 -divide_by 4 [get_pins {u_memory_pll/pllvr_inst/CLKOUTD}]
create_generated_clock -name pixel_25_2 -source [get_pins {u_video_pll/pllvr_inst/CLKOUT}] -master_clock serial_126 -divide_by 5 [get_pins {u_divide_pixel/clkdiv_inst/CLKOUT}]
create_generated_clock -name memory_user_48 -source [get_pins {u_memory_pll/pllvr_inst/CLKOUT}] -master_clock memory_96 -divide_by 2 [get_pins {u_hyperram/u_hpram_top/clkdiv_s0/CLKOUT}]

# Phase-independent FIFO pointer and synchronizer paths. Bound data delay
# below one cycle of the fastest participating domain, with no phase-based
# hold requirement between the independent domains. Local paths are timed.
set_max_delay -from [get_clocks {source_24}] -to [get_clocks {memory_user_48}] 16
set_max_delay -from [get_clocks {memory_user_48}] -to [get_clocks {source_24}] 16
set_max_delay -from [get_clocks {memory_user_48}] -to [get_clocks {pixel_25_2}] 16
set_max_delay -from [get_clocks {pixel_25_2}] -to [get_clocks {memory_user_48}] 16
set_max_delay -from [get_clocks {source_24}] -to [get_clocks {pixel_25_2}] 16
set_false_path -hold -from [get_clocks {source_24}] -to [get_clocks {memory_user_48}]
set_false_path -hold -from [get_clocks {memory_user_48}] -to [get_clocks {source_24}]
set_false_path -hold -from [get_clocks {memory_user_48}] -to [get_clocks {pixel_25_2}]
set_false_path -hold -from [get_clocks {pixel_25_2}] -to [get_clocks {memory_user_48}]
set_false_path -hold -from [get_clocks {source_24}] -to [get_clocks {pixel_25_2}]
