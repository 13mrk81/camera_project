# 0014 — Pixel FIFO prefetch throughput correction

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Finding

The first version of `rgb565_fifo_stream` spent separate cycles requesting and waiting for every 32-bit word, then spent two more cycles emitting its two pixels. That limited the theoretical rate to one word per four pixel clocks and could not sustain a 25.175 MHz pixel stream.

## Change

Reworked the adapter to prefetch the next 32-bit word while the second pixel of the current word is being presented. After initial fill, it can sustain one FIFO read per two pixel clocks, matching two RGB565 pixels per 32-bit word. The read response is captured into a holding register so downstream ready stalls do not lose it.

## Verification status

Static source review only. The one-cycle registered read response of the existing `async_fifo_32` was checked against the request/response sequencing. A directed GHDL testbench is still required for continuous throughput, backpressure, empty-FIFO recovery, first/last pixel and SOF behavior. No compile/synthesis/P&R/board test is claimed.
