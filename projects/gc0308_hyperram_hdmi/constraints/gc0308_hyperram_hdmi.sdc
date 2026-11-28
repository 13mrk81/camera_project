# Primary board reference clocks.
create_clock -name clk8_ref -period 125.000 [get_ports {clk8}]
create_clock -name hdmi_ref_clk -period 37.037 [get_ports {hdmi_ref_clk}]

# Generated clocks:
#   clk24       = 8 MHz -> 24 MHz (camera/SCCB and HyperRAM PLL input)
#   clk96       = 24 MHz -> 96 MHz (restored, known-good HyperRAM PHY clock)
#   clk125875   = 27 MHz -> 125.875 MHz (HDMI 5x serializer clock only)
#   clk_pixel   = clk125875 / 5 = 25.175 MHz
#   usr_clk     = HyperRAM IP clk_out (nominally clk96 / 2 = 48 MHz)
#
# Add/verify generated-clock constraints against the post-synthesis hierarchy
# and timing report. cam_pclk is an asynchronous camera input and must be
# constrained to the actual GC0308 output rate from the final register profile.
# Do not declare asynchronous clock groups until CDC paths are reviewed.
