# 0013 — Continuous HyperRAM frame reader

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Change

Added `hyperram_frame_reader.vhd` as a separate HDMI-oriented read scheduler. It:
- reads the stored frame in sequential fixed-size HyperRAM bursts;
- appends returned 32-bit words to the output asynchronous FIFO;
- does not wait for a UART-era line acknowledgement or FIFO-empty condition between rows;
- checks FIFO occupancy before issuing each burst and reserves a configurable safety margin;
- tracks total words/bursts and reports completion/error.

The existing UART-era `hyperram_line_reader.vhd` is retained unchanged for reference; it is not the intended HDMI reader.

## Explicit assumptions to validate

- One accepted Gowin read command returns exactly eight valid 32-bit beats.
- Address stride 16 remains correct for this generated HyperRAM IP.
- The FIFO write level is a sufficiently conservative occupancy estimate; the safety margin must be validated against the asynchronous FIFO pointer synchronization and actual response cadence.
- The adapter's 21-cycle command spacing is not yet proven for continuous frame reads.

## Verification status

Static source review only. No simulation, Gowin compile, synthesis, P&R, timing/CDC analysis or board test has been run.
