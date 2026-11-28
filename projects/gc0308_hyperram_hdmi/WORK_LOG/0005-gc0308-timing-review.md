# Work Log 0005 — GC0308 DVP Timing Review

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Review completed

Re-read the GC0308 datasheet timing and register definitions against the project's actual camera register profile and the new VFB adapter.

Confirmed from the datasheet:
- VGA valid output is 640x480, while the programmed window is 648x488 (the sensor timing description defines valid width/height as window dimensions minus 8).
- P0:0x24 low five bits value 0x06 selects RGB565; the camera-interface FSM already performs a dedicated readback check for 0x24=0xA6.
- P0:0x25=0x0F enables data, PCLK, HSYNC and VSYNC output.
- P0:0x26=0x03 selects high-valid frame/line signal levels. The timing convention is a low-active VSYNC pulse and high-active HSYNC.
- P0:0x28=0x00 selects divide-by-one at the sensor output divider stage.
- The datasheet specifies up to 30fps at 24MHz in VGA mode.

Important polarity clarification: cam_vsync is high during active frame time and low during the sync/blanking pulse. That is already the negative-polarity VS_N waveform expected by the Video Frame Buffer. The adapter must not invert it; the FIFO control markers preserve its timing relative to the pixel stream.

Byte-order review: the existing RGB565 frame packer preserves arrival order, and the repository's previous MATLAB processing script interprets the first byte as the high byte. The new adapter uses {first_byte, second_byte}. This is consistent with project history but still needs a known-color board capture.

## Documentation updates

- Added docs/GC0308_DVP_TIMING.md with register values, VGA window arithmetic, sync interpretation, clock caveats and byte-order evidence.
- Updated the integration review and CURRENT_STATE.md to link these findings.
- Corrected the camera-interface source comments so "high-valid VSYNC" is not confused with an active-high sync pulse.

## Verification status

- Datasheet review completed.
- Icarus Verilog and GHDL are not installed in the current execution environment; package installation was attempted but unavailable.
- Adapter simulation, Gowin elaboration, synthesis, P&R and board test remain unrun.
