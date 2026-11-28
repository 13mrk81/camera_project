# Tang Nano 4K — 27 MHz board reference.
create_clock -name I_clk -period 37.037 -waveform {0 18.518} [get_ports {I_clk}] -add

# TMDS PLL: 371.25 MHz serializer and /5 = 74.25 MHz pixel clock.
create_clock -name serial_clk -period 2.694 -waveform {0 1.347} [get_nets {serial_clk}] -add
create_clock -name pix_clk -period 13.468 -waveform {0 6.734} [get_nets {pix_clk}] -add

# HyperRAM PLL and user clock (159 MHz memory clock, 79.5 MHz user clock).
create_clock -name memory_clk -period 6.289 -waveform {0 3.144} [get_nets {memory_clk}] -add
create_clock -name dma_clk -period 12.579 -waveform {0 6.289} [get_nets {dma_clk}] -add

# GC0308 camera clocks. XCLK is 371.25/16 = 23.203125 MHz.
# The PCLK period is provisional; replace with measured worst-case if needed.
create_clock -name cam_xclk -period 43.097 -waveform {0 21.548} [get_nets {cam_xclk}] -add
create_clock -name cam_pclk -period 43.097 -waveform {0 21.548} [get_ports {cam_pclk}] -add
create_clock -name cam_pixel_clk -period 86.194 -waveform {0 43.097} [get_nets {cam_pixel_clk}] -add

# The Video Frame Buffer performs camera->DMA and DMA->HDMI buffering.
# Review Gowin CDC/timing reports after IP elaboration; no broad false paths
# are added until the generated IP crossing structure is confirmed.
