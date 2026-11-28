# Current State — Resume Here

Last updated: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`  
Last work-log entry: `0002-reference-snapshot-and-clock-review.md`

## Goal

Integrate the known GC0308 RGB565 camera path with HyperRAM storage and the Tang Nano 4K HDMI/DVI output, preserving upstream references and recording every decision.

## Current verified state

- A complete project-local copy of the Sipeed `camera_hdmi` reference exists under `camera_hdmi_reference/`, including its `.gprj`, README, source tree, IP configs and process-config metadata; it is kept read-only.
- The source review is documented in `docs/REVIEW_AND_INTEGRATION_PLAN.md`.
- GC0308 capture source uses an 8-bit DVP bus, RGB565 configuration (`0x24 = 0xA6`), 640x480 geometry and a four-byte-to-32-bit storage packer.
- Sipeed frame-buffer input/output is 16-bit pixel-oriented; its wrapper is protected and its internals are not reviewable as ordinary RTL.
- Sipeed HyperRAM IP config: W956x8MKY, 8-bit DQ, 22-bit address, 159 MHz, burst 128.
- GC0308 HyperRAM IP config: W956x8MKY, 8-bit DQ, 22-bit address, 96 MHz, burst 32.
- Pin conflicts: Sipeed TMDS data lane 1 on pin 32 conflicts with old UART TX; TMDS data lane 2 on pin 35 conflicts with old 8 MHz clock. Sipeed board clock is pin 45. Sipeed's HDMI PLL is configured for 371.25 MHz serializer, 74.25 MHz pixel clock and 12.5 MHz camera XCLK; the existing GC0308 project expects a 24 MHz camera XCLK.
- The Sipeed sensor block is OV2640/10-bit-specific and cannot be carried into GC0308 integration.
- No integrated RTL, simulation, Gowin compile, synthesis, P&R or hardware test has been completed by this work session.

- First-order 640x480 RGB565 payload: 614,400 bytes/frame; 36.864 MB/s at 60 fps. A 60 Hz display plus 60 fps capture implies at least 73.728 MB/s aggregate payload before protocol overhead and margin.

## Current phase

**Phase: interface reconciliation / architecture decision preparation.** No memory-controller option is selected yet.

## Open questions

1. Is operation required to capture and display continuously at the same time, or is one-frame capture followed by display acceptable?
2. Which memory subsystem should own HyperRAM: Sipeed frame-buffer + paired 159 MHz/burst-128 controller, or the existing GC0308 custom 96 MHz/burst-32 controller/readout?
3. Confirm physical RGB565 byte order at GC0308 output using datasheet and known-color capture.
4. Confirm exact reset and valid timing between GC capture output and a future 16-bit pixel adapter.
5. Establish the correct clock source, PLL outputs, constraints and TMDS electrical settings for the chosen pinout.

## Next actions (in order)

1. Read both HyperRAM IP wrapper port lists and all relevant .ipc/.mod/PLL settings.
2. Build an explicit interface comparison table: command semantics, accepted write beats, read-valid latency, address units, burst length, user clock, reset/calibration.
3. Refine the first-order bandwidth estimate using the exact 640x480 read-window timing from `syn_gen.v`, FIFO depth and controller service latency.
4. Decide between the two memory subsystem alternatives based on those findings and the capture/display requirement.
5. Only then implement the sensor byte-to-pixel adapter and selected top-level integration.
6. Add simulation tests for byte pairing, line/frame markers, memory transaction sequencing and display timing.
7. Run Gowin compile/synthesis/P&R using a real project file; record tool version and full result.
8. Perform board validation and append measured evidence.

## Rules

- Preserve all upstream/reference source snapshots.
- Do not copy OV2640 sensor configuration into GC0308 design.
- Do not connect memory IP blocks solely because port widths match.
- Do not mark any verification gate passed without its evidence.
- Update this file and add a chronological work-log entry at every meaningful checkpoint.
