# Original camera/HyperRAM reference clock.
create_clock -name clk8_ref -period 125.000 -waveform {0 62.500} [get_ports {clk8}]

# HDMI board reference clock. Exact generated PLL clocks are to be added
# after selecting/regenerating the HDMI PLL configuration in Gowin.
create_clock -name hdmi_ref_clk -period 37.037 -waveform {0 18.518} [get_ports {hdmi_ref_clk}]

# Original PLL-derived camera clock: 8 MHz -> 24 MHz.
# Original HyperRAM PLL chain: 24 MHz -> 96 MHz.
# Generated net clock constraints and CDC exceptions must be added only after
# the new top-level and Gowin IP hierarchy are fixed and verified.
