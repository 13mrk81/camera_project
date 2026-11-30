# Primary board reference clocks.
create_clock -name clk8_ref -period 125.000 [get_ports {clk8}]
create_clock -name hdmi_ref_clk -period 37.037 [get_ports {hdmi_ref_clk}]

