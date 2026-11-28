# Current State — Resume Here

Last updated: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`  
Last work-log entry: `0003-video-frame-buffer-contract-and-bandwidth.md`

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

- Gowin IPUG769 states the Video Frame Buffer input DE must be continuous within a line and VSYNC is negative polarity. A simple byte-pair valid pulse every second `cam_pclk` is not a valid direct VFB input at the full byte clock; a correctly phased half-rate pixel clock or equivalent continuous line stream is required.
- Gowin IPUG944 gives nominal efficiencies: 74% for burst128, 42% for burst32. First-order effective bandwidth estimates: Sipeed 159MHz/burst128 ≈235.32 MB/s; GC 96MHz/burst32 ≈80.64 MB/s. At 30fps capture + 60Hz display of 640x480 RGB565, payload demand ≈55.296 MB/s.

## Current phase

**Phase: interface reconciliation / architecture decision preparation.** No memory-controller option is selected yet.

## Open questions

1. The current working assumption is continuous camera-to-HDMI display with a 60 Hz output raster; confirm by project behavior when the stream path is implemented.
2. Compare the Sipeed frame-buffer + paired 159 MHz/burst-128 controller against the existing GC0308 custom 96 MHz/burst-32 controller/readout using the documented efficiency and line-service timing. Sipeed has much greater nominal bandwidth margin; GC has the advantage of existing project validation.
3. Confirm physical RGB565 byte order at GC0308 output using datasheet and known-color capture.
4. Confirm exact reset and valid timing between GC capture output and a future 16-bit pixel adapter.
5. Establish the correct camera pixel clock divider/phase, camera XCLK, PLL outputs, constraints and TMDS electrical settings for the chosen pinout.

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
