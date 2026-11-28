# Primary board reference clocks.
create_clock -name clk8_ref -period 125.000 [get_ports {clk8}]
create_clock -name hdmi_ref_clk -period 37.037 [get_ports {hdmi_ref_clk}]

# Generated clocks:
#   clk96       = 8 MHz -> 96 MHz (single PLL, FBDIV/IDIV = 12, ODIV = 8)
#   clk24       = clk96 / 4 = 24 MHz (same PLL's CLKOUTD, SDIV = 4)
#   clk125875   = 27 MHz -> 126 MHz (HDMI serializer clock)
#   clk_pixel   = clk125875 / 5 = 25.2 MHz (640x480V timing totals 800x525 => 60 Hz)
#   usr_clk     = HyperRAM IP clk_out (nominally clk96 / 2 = 48 MHz)
#
# Add/verify generated-clock constraints against the post-synthesis hierarchy
# and timing report. clk24 and clk96 are related outputs of one PLL. cam_pclk is an asynchronous camera input and must be
# constrained to the actual GC0308 output rate from the final register profile.
# Do not declare asynchronous clock groups until CDC paths are reviewed.
