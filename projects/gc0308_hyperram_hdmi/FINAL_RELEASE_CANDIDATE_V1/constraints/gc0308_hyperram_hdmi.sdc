# Tang Nano 4K board reference input: 27 MHz oscillator on FPGA pin 45.
create_clock -name hdmi_ref_clk -period 37.037 [get_ports {hdmi_ref_clk}]

# Expected generated clocks from the configured IP:
#   clk24     = 27 MHz * 8 / 9 = 24 MHz (camera XCLK / SCCB clock domain)
#   clk126    = 27 MHz * 14 / 3 = 126 MHz (HDMI 5x and HyperRAM memory clock)
#   clk_pixel = clk126 / 5 = 25.2 MHz (SVO 640x480V mode, 800 x 525 totals)
#   usr_clk   = HyperRAM IP clk_out; expected nominally about 63 MHz.
#
# Generated-clock constraints are intentionally not guessed here: obtain the
# actual post-synthesis net names from Gowin, add create_generated_clock
# constraints, and verify all clock relationships in the timing report.
#
# cam_pclk is an asynchronous input from GC0308. Constrain it to the measured
# sensor PCLK after the final register profile is loaded. Review CDC paths
# before declaring asynchronous clock groups.
