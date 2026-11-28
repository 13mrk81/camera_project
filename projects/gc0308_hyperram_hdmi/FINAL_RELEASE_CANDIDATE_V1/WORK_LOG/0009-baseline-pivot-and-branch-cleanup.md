# 0009 — Baseline pivot and branch cleanup

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## User-confirmed decisions

- Move the original `clk8` input from package pin 35 to pin 10.
- Remove the top-level LED output; pin 10 must not be shared with LED.
- Keep the 8 MHz -> 24 MHz camera PLL and 24 MHz -> 96 MHz HyperRAM PLL chain.
- Continue on this non-main branch.
- The new HDMI implementation must not be based on Sipeed's camera bring-up / OV2640 / VFB / HyperRAM integration.
- Keep this branch dedicated to HDMI implementation; the standalone camera/HyperRAM/UART project remains in `main`.

## Changes in this checkpoint

- Removed the previous experimental branch tree and rebuilt the branch as an HDMI-only workspace.
- Imported the camera capture, RGB565 packing, HyperRAM IP, and original read-side support RTL from `main/gowin_cameradrive` as source material.
- Imported only SVO encoder/TMDS support RTL from the Sipeed `hdmi_720p` reference. The Sipeed camera controller, VDMA, Video Frame Buffer, HyperRAM controller and test-card generator are not included.
- Added revised pin constraints: `clk8` on pin 10, HDMI lane 2 on pins 35/34, HDMI reference clock on pin 45, and no LED port/pin assignment.
- Added initial SDC declarations for 8 MHz and 27 MHz input references.

## Important clock clarification

The board now has two distinct reference clocks in the intended top-level interface:
- `clk8` on pin 10: original camera/HyperRAM system reference.
- `hdmi_ref_clk` on pin 45: 27 MHz reference for the Sipeed-derived 720p60 HDMI clock generator.

The HDMI PLL must be configured from 27 MHz to the required 371.25 MHz serial clock (and /5 pixel clock 74.25 MHz). This does not replace or modify the original 8 -> 24 -> 96 MHz clock chain.

## Not yet completed / not verified

- No new integrated top-level has been committed yet.
- The original HyperRAM readout is currently line-oriented and UART-era; it must be adapted to a continuous HDMI pixel-stream contract, including buffering/backpressure and frame/line boundaries.
- No SVO encoder integration with the HyperRAM read path yet.
- No Gowin project file has been finalized for the new top.
- No simulation, Gowin compile, synthesis, P&R, timing/CDC closure or board test has been run.

## Next actions

1. Derive a non-UART top from the original `Camera_HyperRAM_OneFrame` writer path; remove UART protocol, UART serializer and status dependencies.
2. Preserve the existing GC0308 configuration/capture and HyperRAM write interface exactly, including the generated IP and PLL configuration.
3. Adapt HyperRAM read scheduling and line buffering for the HDMI pixel clock domain; do not connect the UART serializer directly to the video encoder.
4. Connect RGB565 pixels to the SVO 24-bit input stream with correct SOF, valid/ready handling, and 640x480 active region timing.
5. Add HDMI PLL/clock constraints, then simulate and compile before claiming a working image.
