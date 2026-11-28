# 0025 — Live frame writer, four-slot ownership and top-level integration

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## Implemented in this change

- Updated `camera_interface.vhd` for repeated frame capture. It now exposes a frame-start pulse, accepts a synchronized capture-enable level, skips a sensor frame when no HyperRAM slot is free, and returns to VSYNC wait after a completed frame. Camera SCCB configuration remains the existing GC0308 profile.
- Added `rgb565_live_frame_packer.vhd`: per-frame byte/word accounting and RGB565 packing without requiring a global reset between frames.
- Added `hyperram_frame_writer.vhd`: reads the existing input async FIFO, assembles complete 8-word bursts and submits them through the arbiter valid/ready handshake.
- Reworked `hyperram_frame_reader.vhd` to accept a per-frame start pulse and dynamic base address, allowing repeat reads and frame-slot swaps.
- Added `frame_slot_controller.vhd` with four HyperRAM frame slots. One can be displayed, one or more can be ready, one can be written and one spare slot absorbs phase skew. This is deliberately separate from the two streaming FIFOs.
- Added `gc0308_hyperram_hdmi_top.vhd`, connecting camera capture, input FIFO, writer, shared arbiter, reader, output FIFO, RGB565->RGB888 stream adapter, SVO and TMDS.
- Added HDMI PLLVR and CLKDIV wrappers based on Sipeed's `hdmi_720p` reference only. No camera/VDMA logic was imported from Sipeed.
- Added Gowin project manifest, constraints and an explicit HyperRAM IP regeneration note.

## Frame storage map

Each frame spans 307,200 22-bit HyperRAM user-address units. Four slots:
- Slot 0 base 0
- Slot 1 base 307,200
- Slot 2 base 614,400
- Slot 3 base 921,600
- End-exclusive address 1,228,800 units

This is 2,457,600 bytes total, within the nominal 8 MB HyperRAM. The four-slot ring avoids requiring the next capture start to coincide exactly with the HDMI display-frame boundary.

## Clock plan

- 8 -> 24 MHz original camera clock remains on PLL #1.
- 27 -> 125.875 MHz HDMI/HyperRAM PHY clock on PLL #2.
- CLKDIV /5 -> 25.175 MHz HDMI pixel clock.
- HyperRAM IP is configured for 126 MHz (nearest integer MHz configuration value).

The checked-in generated HyperRAM RTL remains the original 96 MHz build. It must be regenerated from the updated .ipc before compiling/programming. See `IP_REGENERATION_REQUIRED.md`.

## Explicit limitations / verification

- No testbench was added, per user instruction.
- No Gowin compile, synthesis, P&R, timing/CDC analysis or board test was run in this environment.
- The top-level and module connections are staged but **not yet validated by Gowin**.
- The exact HyperRAM IP generator acceptance of 126 MHz and the generated user-clock/timing behavior must be confirmed in Gowin IDE.
- The SVO input start/prefetch timing and four-slot scheduling must be validated on the board.
- The camera's actual configured frame rate must be confirmed from the sensor output; this RTL does not prove that the register profile yields exactly 30.000 fps.
- The generated IP source must be regenerated before this project can build correctly.

## Next board bring-up sequence

1. Regenerate HyperRAM IP at 126 MHz.
2. Compile the Gowin project and fix syntax/IP binding issues from the actual IDE diagnostics.
3. Run P&R and inspect PLL, HyperRAM and HDMI serializer timing.
4. Program the board; first confirm HDMI link/timing with a stable camera frame.
5. Confirm repeated 60 Hz display, then check frame-slot swap and camera 30 fps.
6. Inspect overflow/error flags if the image tears or stalls. Do not increase clocks until timing and memory service are measured.
