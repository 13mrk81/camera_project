# Primary board reference clocks.
create_clock -name clk8_ref -period 125.000 [get_ports {clk8}]
create_clock -name hdmi_ref_clk -period 37.037 [get_ports {hdmi_ref_clk}]

# Derived clocks from the two PLLs and the HDMI clock divider.
create_generated_clock -name clk96 -source [get_ports {clk8}] -multiply_by 12 [get_nets {clk96}]
create_generated_clock -name clk24 -source [get_nets {clk96}] -divide_by 4 [get_nets {clk24}]
create_generated_clock -name clk126 -source [get_ports {hdmi_ref_clk}] -multiply_by 14 -divide_by 3 [get_nets {clk126}]
create_generated_clock -name clk_pixel -source [get_nets {clk126}] -divide_by 5 [get_nets {clk_pixel}]

# Generated clocks:
#   clk96       = 8 MHz -> 96 MHz (single PLL, FBDIV/IDIV = 12, ODIV = 8)
#   clk24       = clk96 / 4 = 24 MHz (same PLL's CLKOUTD, SDIV = 4)
#   clk126   = 27 MHz -> 126 MHz (HDMI serializer clock)
#   clk_pixel   = clk126 / 5 = 25.2 MHz (640x480V timing totals 800x525 => 60 Hz)
#   usr_clk     = HyperRAM IP clk_out (nominally clk96 / 2 = 48 MHz)
#
# Verify generated-clock targets against the post-synthesis hierarchy and timing report.
# The HyperRAM IP user clock and cam_pclk still need their actual frequencies confirmed.
# cam_pclk is an asynchronous camera input and must be
# constrained to the actual GC0308 output rate from the final register profile.
# Do not declare asynchronous clock groups until CDC paths are reviewed.
