# 0012 — RGB565 FIFO to RGB888 pixel stream

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Change

Added `rgb565_fifo_stream.vhd` to bridge the existing 32-bit asynchronous FIFO read interface to the SVO pixel stream:
- Reads one 32-bit word only when the current two-pixel word has been consumed.
- Emits the first pixel from bits [31:16], then the second from [15:0], matching the existing frame packer.
- Expands RGB565 channels to RGB888 by bit replication.
- Holds each pixel stable until the downstream valid/ready handshake completes.
- Marks only the first pixel of the one-shot frame with SOF.
- Exposes a frame-complete pulse and a sticky protocol error.

The FIFO read clock must be the HDMI pixel clock. The FIFO's registered `fifo_valid_i` response is explicitly awaited before latching a word.

## Not yet integrated

This is only the pixel-format/stream adapter. It does not schedule HyperRAM reads, solve frame-buffer arbitration, or create the asynchronous FIFO. The integrated top-level and continuous read scheduler remain pending.

## Verification status

Static review only. No VHDL simulation, Gowin compile, synthesis, P&R or hardware validation has been run.
