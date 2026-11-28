# Work Log 0007 — Pixel-Pair Boundary Error Handling

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## RTL review

Reviewed the adapter's VSYNC control-marker write path. A VSYNC transition now flags byte_pair_error if either:
- a first byte is pending (byte_phase=1), or
- cam_byte_valid is unexpectedly asserted on the transition edge.

Previously only the second condition was flagged, which could silently discard a pending first byte if the valid signal dropped at the same boundary.

This is a defensive sticky-error improvement; normal complete RGB565 lines are unchanged.

## Verification

The Icarus testbench was not run because iverilog/vvp are unavailable. No Gowin compile, synthesis, P&R or board test was run.
