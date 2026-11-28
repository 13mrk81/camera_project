# GC0308 + HyperRAM + HDMI

Status: integration audit and interface reconciliation. **No integrated RTL build is claimed yet.**

## Goal

Capture one 640x480 RGB565 frame from GC0308, store it in the Tang Nano 4K's W956x8MKY HyperRAM, and display it through the board's HDMI/DVI-TMDS output.

## Reference baselines

- GC0308 capture and existing HyperRAM path: `gowin_cameradrive/` on `main`.
- Sipeed video/frame-buffer/HDMI path: `references/sipeed_tangnano4k/camera_hdmi/` on `main`; the project-local copy is preserved under this directory's `camera_hdmi_reference/`.
- The reference snapshots are evidence sources, not an instruction to connect incompatible IP blocks directly.

## Current findings

1. GC0308 is configured for RGB565 (register page 0, `0x24 = 0xA6`) and exposes an 8-bit DVP bus.
2. The GC0308 packer groups four sequential bytes into a 32-bit word; its documented byte order is two RGB565 pixels per word.
3. Sipeed's frame-buffer input is 16-bit pixel data with pixel clock, frame sync and data-enable. Its protected frame-buffer IP is configured for 16-bit video, 32-bit memory data, 22-bit address, three frame buffers, and burst length 128.
4. Sipeed's HyperRAM IP is configured for 159 MHz and burst mode 128. The existing GC0308 project's HyperRAM IP is configured for 96 MHz and burst mode 32. These are different configurations and must not be treated as interchangeable.
5. Sipeed's original camera input is 10-bit and its OV2640 setup must not be used for GC0308. The reference source includes a RAW10-to-RGB565-like expression; it is not a valid GC0308 byte-pair adapter.
6. The existing pin maps conflict: Sipeed TMDS data lanes occupy package pins 32 and 35, which the GC0308 project used for UART TX and the 8 MHz reference clock. The Sipeed top instead takes a 27 MHz board clock on pin 45.
7. The protected Frame Buffer implementation prevents source-level inspection of its internal CDC, scheduling and overflow behavior.

See [the detailed review](docs/REVIEW_AND_INTEGRATION_PLAN.md) and [the chronological work log](WORK_LOG/CURRENT_STATE.md and the latest numbered entry in WORK_LOG/).

## Non-negotiable integration rules

- Do not modify the upstream reference snapshots.
- Keep GC0308 SCCB configuration and RGB565 capture semantics sensor-specific.
- Compare complete controller/frame-buffer interfaces before selecting a memory path.
- Treat every clock-domain crossing and reset release as an explicit verification item.
- Preserve source provenance and record every consequential decision in `WORK_LOG/`.
- Never label a synthesis, P&R or board test as passed unless the actual tool run or hardware observation is recorded.

## Current status

- [x] Initial source inventory and baseline audit.
- [x] Re-review of GC0308 capture, packing, HyperRAM configuration and Sipeed video top.
- [x] Record clock, data-width, memory-IP and pin conflicts.
- [x] Establish persistent work-log and recovery state.
- [x] Preserve the complete Sipeed camera-HDMI reference project under `camera_hdmi_reference/`.
- [x] Derive first-order frame size and payload bandwidth; identify the Sipeed XCLK mismatch.
- [ ] Select and document the memory/frame-buffer integration boundary.
- [ ] Implement GC0308 byte-to-pixel adapter and selected integration top.
- [ ] Add simulation testbench and reference-model checks.
- [ ] Create/validate Gowin project and constraints.
- [ ] Run synthesis and place-and-route.
- [ ] Validate on Tang Nano 4K hardware.
