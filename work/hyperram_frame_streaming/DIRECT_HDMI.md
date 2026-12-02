# GC0308 P3 → HyperRAM → HDMI

This build uses the P3 FFC connector pinout for a compatible 24-pin DVP camera
module on Tang Nano 4K. It uses SCCB for sensor configuration and sends live
RGB565 frames through the existing HyperRAM pipeline to HDMI. Camera video
uses a 640×480 active raster and HDMI refreshes at 60 Hz.

1. With the board unpowered, verify the FFC orientation, module pinout and
   supply against the board schematic, then connect the camera and HDMI.
2. Open `gc0308_live_hdmi.gprj` in Gowin 1.9.11.03 Education and run
   synthesis and place-and-route. The equivalent command is
   `gw_sh build_live.tcl`. The package also includes the generated
   `gc0308_direct_hdmi.fs` for SRAM Program.
3. Video starts automatically following successful sensor configuration and
   capture of the first complete frame. S2 restarts the design on release.

| Camera signal | P3 pin | FPGA pin |
| --- | ---: | ---: |
| SDA | 3 | 46 |
| SCL | 5 | 44 |
| VSYNC | 7 | 43 |
| HREF | 9 | 42 |
| XCLK | 13 | 33 |
| PCLK | 17 | 41 |
| D0 through D7 | 19, 21, 22, 20, 18, 16, 14, 12 | 17, 19, 20, 18, 16, 23, 39, 40 |

The controller reads back the chip ID, the RGB565 format and the timing
registers. This build uses fixed HBLANK 906 and VBLANK 12. It targets 30 fps
for a 24 MHz internal row timing clock. Actual sensor cadence is a hardware
measurement. Capture waits for the next complete DVP frame boundary after
readback and proceeds at the sensor's cadence. The HDMI controller replays
the last complete frame as needed. [Tang Nano 4K schematic](https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_4k_schematic.pdf).

## Verification

The Gowin implementation report shows zero setup and hold violations,
with worst setup and hold slack of 0.468 ns and 0.557 ns. Recovery and
removal margins are 0.126 ns and 1.805 ns. The 48 MHz PCLK pad budget
and the generated clocks are in the packaged timing report.

The SCCB test demonstrates that successful register readback arms the
capture path with no prior VSYNC reception. A wrong chip ID keeps it
disarmed. The capture test verifies incomplete-frame rejection and
next-frame recovery. Tests simulate the bus and pixel timing. The actual
module, sensor cadence and HDMI image still require a physical test.
