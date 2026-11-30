# 0011 — SVO pixel-stream transmitter wrapper

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Change

Added `svo_stream_tx.v`, a standalone adapter with:
- RGB888 pixel input, valid/ready and start-of-frame marker.
- SVO video timing/encoding.
- Three TMDS data encoders.
- Gowin OSER10 serialization and ELVDS_OBUF differential outputs.
- Pixel-clock-domain reset release qualified by PLL lock.

The module intentionally contains no camera, HyperRAM, VDMA, frame buffer or test-card source. The future top-level must provide a correctly buffered pixel stream and the required pixel/5x-pixel clocks.

## Important integration constraints

- The default SVO mode remains `640x480V`; the top-level may override the parameter only after the actual HDMI timing and clock plan are verified.
- The producer must hold pixel data/valid until `pixel_ready_o` is asserted.
- `pixel_sof_i` must mark exactly the first active pixel of each frame.
- The output encoder is permanently ready, matching the reference TMDS pipeline.

## Verification status

- Wrapper source added; no project manifest or integrated top-level yet.
- No simulation, Gowin synthesis, P&R, timing/CDC closure or board validation has been run.
