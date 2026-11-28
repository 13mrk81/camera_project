# Simulation

Run the byte-to-pixel/line adapter unit test with:

    ./sim/run_pixel_adapter_tb.sh

Requirements: Icarus Verilog (iverilog and vvp).

The testbench drives two 640-pixel RGB565 lines with different blanking lengths and checks:
- RGB565 byte order;
- exactly 640 contiguous DE samples per line;
- line boundary recovery independent of line-start phase;
- VSYNC transition markers remain ordered with pixel data;
- no odd-byte, FIFO-overflow or FIFO-underflow flags.

clkdiv_model.v is a behavioral model for the Gowin CLKDIV primitive and is for unit simulation only. It is not part of the Gowin project.

This test has been written but not run yet. It assumes cam_pclk continues through VSYNC transitions; it does not model PCLK gating controlled by GC0308 register P0:0x26[5:4]. It does not verify the protected Gowin frame-buffer IP, HyperRAM controller, PLL implementation or HDMI serializer.
