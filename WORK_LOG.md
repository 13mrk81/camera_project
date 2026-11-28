# Work Log — GC0308 + HyperRAM + HDMI

## 2026-11-28 — Clean baseline reset

### Decisions
- Use `main:gowin_cameradrive` as the camera/GC0308/HyperRAM baseline.
- Use `main:references/sipeed_tangnano4k/hdmi_720p` only as the HDMI
  timing/encoder/TMDS reference.
- Do not derive the design from Sipeed's OV2640 camera-to-HDMI example.
- Preserve the camera project's 8 MHz -> 24 MHz and 24 MHz -> 96 MHz clock
  generation.
- Move external `clk8` from pin 35 to pin 10.
- Remove the unused `O_led` top-level port to free pin 10.
- Remove UART from the new HDMI top-level while retaining the existing
  camera configuration and HyperRAM write path.

### Branch cleanup
- Replaced the previous mixed experimental branch tree with a clean HDMI-only
  working layout.
- Removed old experimental project folders and prior-version directories from
  this branch. The original camera/UART project remains in `main`.
- Preserved the source camera project as the starting snapshot under
  `camera_hdmi/` and the Sipeed HDMI reference under `references/`.

### Important implementation observations
- The Sipeed `svo_hdmi` wrapper instantiates `svo_tcard` internally. It must
  be adapted so the HyperRAM pixel stream, not the test-card generator, feeds
  `svo_enc`.
- `svo_enc` expects a 24-bit pixel stream and a one-bit start-of-frame marker
  with valid/ready handshake. RGB565 therefore needs a defined RGB888
  conversion at the HDMI boundary.
- The SVO source in this repository defaults to `640x480V`; despite the
  directory name `hdmi_720p`, do not assume it is configured for 720p.
- HyperRAM read latency/burst behavior must be absorbed by a suitable
  line/pixel buffer. Do not connect a bursty read interface directly to the
  HDMI pixel consumer without flow control.

### Validation status
- Repository tree and source files inspected.
- No RTL integration has yet been claimed as complete.
- No simulation, Gowin synthesis, place-and-route, timing/CDC analysis or
  physical board test has been run for this clean baseline.
