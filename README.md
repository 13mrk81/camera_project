# GC0308 + HyperRAM + HDMI

This branch is dedicated to the HDMI implementation derived from the repository's
known camera/HyperRAM project. It is **not** derived from Sipeed's OV2640
camera-to-HDMI integration.

## Authoritative starting points

- Camera, GC0308 configuration, RGB565 capture, HyperRAM writer/reader and clock
  generation: `camera_hdmi/` (copied from `main:gowin_cameradrive`).
- HDMI timing, SVO encoder and TMDS output reference:
  `references/sipeed_tangnano4k/hdmi_720p/`.

The Sipeed reference is used only for HDMI output/timing/TMDS logic. Its camera
capture path and VDMA/framebuffer path are not the source of this integration.

## Intended signal path

GC0308 -> existing camera capture/RGB565 packing -> existing HyperRAM write
path -> HyperRAM readout -> pixel/line buffering across clock domains ->
RGB565 to RGB888 -> SVO video encoder -> TMDS serializer/output.

UART is to be removed from the HDMI top-level. The HyperRAM write path and
camera initialization/configuration are to remain based on the camera project.

## Clock and pin decisions

- External `clk8`: 8 MHz, moved from FPGA pin 35 to FPGA pin 10.
- Camera XCLK: preserve the existing 8 MHz -> 24 MHz PLL.
- HyperRAM clocking: preserve the existing 24 MHz -> 96 MHz PLL.
- HDMI TMDS data lane 2 remains on the HDMI example's pin 35/34 pair.
- The unused `O_led` top-level output is removed to free pin 10 for `clk8`.

These are the agreed integration constraints; the actual edited constraints and
top-level must be checked before claiming the implementation is complete.

## Status

Initial clean HDMI branch baseline created. The previous experimental
Sipeed-camera-based integration is intentionally not used as the implementation
baseline. RTL integration, UART removal, output buffering, constraints,
simulation, Gowin synthesis/P&R and board validation remain pending until
explicitly recorded in the work log.
