# 0026 — Integration audit and top-level port correction

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## Audit completed

- Confirmed the new top-level has no UART ports or UART transmit logic.
- Confirmed the Sipeed-derived code used is limited to the HDMI PLLVR, CLKDIV, SVO encoder and TMDS serializer/output. No OV2640, VDMA or Sipeed camera/frame-buffer controller is instantiated.
- Confirmed the top-level exposes `cam_clk` and the pin constraint maps it to pin 33.
- Confirmed `clk8` is mapped to pin 10 and the former LED output is absent.
- Confirmed the two async streaming FIFOs are present in the intended locations: camera->writer and reader->pixel-stream.
- Confirmed the four HyperRAM frame-slot bases fit within the 22-bit user address space.
- Confirmed the Gowin project manifest keeps the old 96 MHz generated HyperRAM VHDL source disabled. It must be regenerated at 126 MHz from the updated .ipc and then enabled.

## Correction

The first top-level draft omitted the `cam_clk` output port while assigning the internal camera clock signal. Added the port and committed the correction in the follow-up top-level fix.

## Validation boundary

- No testbench was created.
- GHDL is not installed in the current execution environment.
- No Gowin IDE compile, IP regeneration, synthesis, P&R, timing/CDC report or board test has been run.
- Therefore this is an integrated RTL candidate, not a verified build. The first external action is HyperRAM IP regeneration, followed by Gowin compile diagnostics.

