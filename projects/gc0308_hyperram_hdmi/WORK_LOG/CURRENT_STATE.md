# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0009-baseline-pivot-and-branch-cleanup.md

## Required baseline

Use `main/gowin_cameradrive` for GC0308 configuration/capture, RGB565 packing, original HyperRAM writer and original HyperRAM memory IP. Do not use the previous integrated Sipeed camera project as a design baseline.

Use `references/sipeed_tangnano4k/hdmi_720p` only as reference for SVO video encoding/TMDS output and the 720p60 clock/timing implementation. The Sipeed camera controller, VDMA, Video Frame Buffer, HyperRAM controller and test pattern source are excluded from the HDMI implementation.

## Confirmed board clock/pin plan

| Signal | Pin | Frequency / role |
|---|---:|---|
| `clk8` | 10 | 8 MHz original system reference |
| `hdmi_ref_clk` | 45 | 27 MHz HDMI PLL reference |
| `cam_clk` | 33 | 24 MHz camera XCLK from original 8->24 PLL |
| HDMI TMDS clock | 28/27 | differential pair |
| HDMI data 0 | 30/29 | differential pair |
| HDMI data 1 | 32/31 | differential pair |
| HDMI data 2 | 35/34 | differential pair |
| GC0308 SCCB | 44/46 | SCL/SDA |
| GC0308 sync/PCLK | 43/42/41 | VSYNC/HSYNC/PCLK |
| GC0308 data | 22,21,17,19,20,18,16,23 | D[0..7] |
| Trigger/reset | 14/15 | active-low board controls |

No LED top-level port or pin assignment is retained.

## Original clock chain to preserve

- 8 MHz `clk8` -> 24 MHz camera clock.
- 24 MHz -> 96 MHz HyperRAM-related PLL output.
- HDMI uses an independent 27 MHz input on pin 45; expected 371.25 MHz serializer clock and 74.25 MHz pixel clock for 720p60.

## Branch contents

This branch is intentionally restricted to the HDMI workspace and the minimum SVO encoder/TMDS reference RTL required for HDMI. The previous Sipeed-camera-based integration has been removed. The independent camera/HyperRAM/UART implementation remains in `main`.

## Current implementation status

The branch has been cleaned and pivoted to the correct source baseline. Baseline camera/HyperRAM RTL and SVO encoder/TMDS source blocks are staged in the HDMI project tree. Pin constraints and work logs are updated.

The integrated HDMI top-level, UART-free adaptation, HyperRAM readout-to-video buffering, and Gowin project manifest are still pending. Do not treat the current tree as build-ready.

## Next actions

1. Inspect original top's capture/write path and isolate UART-independent signals.
2. Create the new top-level without `uart_tx_o`, UART protocol, UART serializer or `O_led`.
3. Preserve the existing camera configuration and HyperRAM writer; no reimplementation of the camera path from Sipeed.
4. Define the memory-read-to-video FIFO/line-buffer contract and implement the read adapter for continuous HDMI consumption.
5. Integrate SVO encoder/TMDS with explicit valid/ready/SOF handling.
6. Finalize Gowin project and timing constraints; run simulation, Gowin compile, synthesis, P&R, timing and CDC checks.
7. Perform board validation and record measured results.
