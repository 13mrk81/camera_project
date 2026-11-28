# GC0308 + HyperRAM + HDMI

Status: initial RTL integration and project skeleton committed. No simulation, Gowin compile, synthesis, P&R or hardware success is claimed.

## Goal

Continuously capture 640x480 RGB565 frames from GC0308, store/manage frames in the Tang Nano 4K W956x8MKY HyperRAM, and display the camera stream through the board's 720p60 HDMI/DVI-TMDS output.

## Selected integration boundary

- GC0308 SCCB configuration and continuous DVP capture are derived from the existing gowin_cameradrive implementation.
- A new 8-bit-to-16-bit adapter pairs RGB565 bytes, carries VSYNC/EOL markers through a small dual-clock FIFO, and supplies continuous DE to the Gowin Video Frame Buffer.
- Sipeed's Video Frame Buffer is kept paired with its 159 MHz / burst-128 HyperRAM controller.
- Sipeed's 720p60 timing and TMDS output path are retained, while OV2640-specific camera logic and UART output are not used.
- The old GC custom 96 MHz / burst-32 controller remains an untouched reference, not part of the live HDMI top.

See the detailed integration review, current resume state, and the latest numbered entry in WORK_LOG.

## Project layout

- camera_hdmi_reference/: complete immutable Sipeed source snapshot.
- src/: integrated top, GC0308 camera wrapper/interface, SCCB engine and pixel adapter.
- ip/: project-local TMDS PLL wrapper/config.
- project/: Gowin project file.
- constraints/: board pin and timing constraints.
- sim/: adapter testbench, CLKDIV simulation model and run script.
- docs/: source audit, interfaces, architecture choice, GC0308 DVP timing notes and verification plan.
- WORK_LOG/: chronological log and recovery state.

## Important constraints

- Do not edit the reference snapshot or upstream baselines.
- The GC0308 camera XCLK target is 23.203125 MHz from the project-local TMDS PLL divider 16; verify with Gowin and on hardware.
- VFB input DE must be continuous per line; do not bypass the pixel FIFO adapter.
- The new PNR report must confirm the HyperRAM pins match the known-good baseline mapping.
- Treat the protected frame-buffer IP as a black box; validate its documented interface and observed behavior.

## Status checklist

- [x] Source inventory and baseline audit.
- [x] Complete Sipeed reference snapshot.
- [x] HyperRAM interface/bandwidth review.
- [x] Select memory/frame-buffer integration boundary.
- [x] Initial GC0308 continuous-capture and byte-to-pixel RTL.
- [x] Integrated video top and initial Gowin project/constraints.
- [x] Adapter testbench and run script written.
- [ ] Run adapter simulation.
- [ ] Gowin IP regeneration and project compile.
- [ ] Synthesis, P&R, timing and CDC closure.
- [ ] Board validation and measured image/frame integrity.
