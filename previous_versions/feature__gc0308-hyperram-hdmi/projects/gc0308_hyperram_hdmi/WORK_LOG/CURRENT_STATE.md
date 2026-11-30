# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0026-integration-audit-and-port-correction.md

## User decisions

- Baseline is the existing GC0308 + HyperRAM project, not Sipeed's OV2640/VDMA camera-HDMI project.
- Do not add testbenches; user will validate directly on Tang Nano 4K.
- Keep two streaming FIFOs: camera->HyperRAM input FIFO and HyperRAM->HDMI output FIFO.
- Camera target is 30 unique fps; SVO output target is approximately 60 Hz with frame replay.
- clk8 moved to pin 10; remove the old LED output.

## Added live pipeline RTL

- `camera_interface.vhd`: repeated capture with frame-start event and capture-enable gate.
- `rgb565_live_frame_packer.vhd`: per-frame RGB565 packer.
- `hyperram_frame_writer.vhd`: input FIFO -> 8-word burst requests to arbiter.
- `hyperram_burst_arbiter.vhd`: single-owner shared HyperRAM user interface.
- `hyperram_frame_reader.vhd`: dynamic base address and restartable full-frame read.
- `frame_slot_controller.vhd`: four-slot ownership ring.
- `gc0308_hyperram_hdmi_top.vhd`: connects camera, both streaming FIFOs, HyperRAM path, SVO and TMDS; exposes the 24 MHz camera master clock on the top-level.

## Frame map

22-bit user-address units, each frame span = 307,200 units:
- Slot 0: 0
- Slot 1: 307,200
- Slot 2: 614,400
- Slot 3: 921,600
- End-exclusive: 1,228,800 units (2,457,600 bytes).

## Clock plan and critical IP requirement

- PLL #1: clk8 8 MHz -> clk24 24 MHz for camera/SCCB.
- PLL #2: HDMI ref 27 MHz -> 125.875 MHz.
- CLKDIV /5 -> 25.175 MHz pixel clock.
- HyperRAM memory clock uses 125.875 MHz; .ipc set to MEMORY_CLK=126 MHz.

**The checked-in HyperRAM generated RTL is still the original 96 MHz output. It must be regenerated in Gowin IDE from the updated .ipc before compiling/programming.** See `IP_REGENERATION_REQUIRED.md`.

## Project and constraints

- Project manifest: `gc0308_hyperram_hdmi.gprj`
- Constraints: `constraints/gc0308_hyperram_hdmi.cst`, `.sdc`
- PLL/CLKDIV generated wrappers added under `src/gowin_pllvr` and `src/gowin_clkdiv`.

## Validation status

No testbench, simulation, Gowin compile, synthesis, P&R, timing/CDC closure or board test has been performed. GHDL is not installed in the current execution environment. The top-level is an integration candidate, **not yet build-verified**. Actual camera frame rate and SVO timing/prefetch must be checked on hardware.
