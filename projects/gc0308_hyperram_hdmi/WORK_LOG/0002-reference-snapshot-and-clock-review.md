# Work Log 0002 — Reference Snapshot and Clock Review

Date: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`

## Work performed

1. Corrected the project-local reference layout so the Sipeed source is isolated under `camera_hdmi_reference/`, rather than mixed with integration files.
2. Replaced the partial source-only copy with the complete Sipeed `camera_hdmi` project snapshot from the repository's `main` baseline: README, Gowin project file, source tree, IP configuration files and project-process metadata. The snapshot is not edited.
3. Re-checked both PLL configurations and the camera XCLK assignment.
4. Added first-order frame-size and bandwidth arithmetic to the integration review.
5. Updated the resume file and project directory skeleton.

## Additional verified clock finding

The Sipeed top assigns `XCLK = clk_12M`. The checked `TMDS_PLLVR.ipc` config sets:
- input: 27 MHz;
- serializer clock: 371.25 MHz;
- divided output: 12.5 MHz.

The source comment labels this output as 24 MHz, but the checked IP configuration says 12.5 MHz. Do not reuse it for GC0308 as though it were the 24 MHz clock used by the existing GC0308 project. The memory PLL is separately configured for 159 MHz.

## Bandwidth arithmetic

For 640x480 RGB565, each frame is 307,200 pixels / 614,400 bytes (600 KiB).
- 30 fps: 18.432 MB/s one-way payload.
- 60 fps: 36.864 MB/s one-way payload.
- Simultaneous 60 fps capture and 60 Hz display: at least 73.728 MB/s aggregate payload before protocol overhead, refresh and margin.

This does not establish the HyperRAM controller's sustainable throughput. The 720p60 output raster consumes the 640x480 window in active intervals; the read FIFO must cover peak consumption and memory service gaps.

## Current structural state

`projects/gc0308_hyperram_hdmi/` now contains:
- project README;
- immutable `camera_hdmi_reference/` snapshot;
- integration review and plan;
- `WORK_LOG/CURRENT_STATE.md`;
- chronological work-log entries.

The `src/`, `sim/`, `constraints/` and `project/` directories are placeholders for the next implementation phase; no integrated RTL is claimed.

## Verification

- GitHub tree and file contents checked after the reference-copy correction.
- No RTL simulation, Gowin compile, synthesis, P&R or hardware test run.
