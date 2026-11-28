# Work Log 0006 — PCLK/VSYNC Assumptions and Status LED

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Review findings

- GC0308 register P0:0x26 bits [5:4] control whether PCLK is allowed around HSYNC/VSYNC. The current profile value 0x03 clears both bits.
- The camera capture FSM and new adapter observe VSYNC transitions on cam_pclk edges. The adapter testbench currently assumes PCLK continues through the VSYNC pulse; it does not model PCLK gating.
- Added this as an explicit hardware verification item in the DVP timing note, simulation README and constraints README. Do not change the validated camera profile blindly; first inspect PCLK/VSYNC on the board.
- The Tang Nano 4K status LED is active-low in the inherited board convention. Updated O_led so low means the camera/memory/video path is healthy and ready.

## Files changed

- src/video_top.v: active-low LED status.
- docs/GC0308_DVP_TIMING.md: PCLK gating caveat.
- sim/README.md: simulation coverage limitation.
- constraints/README.md: active-low LED and PCLK measurement requirement.
- WORK_LOG/CURRENT_STATE.md: updated resume state.

## Verification status

No hardware scope capture, Icarus simulation, Gowin compile, synthesis, P&R or board test was run. The PCLK/VSYNC behavior remains an explicit open verification item.
