# Synthetic GC0308 video through HyperRAM and HDMI

This Gowin project targets the Sipeed Tang Nano 4K, device `GW1NSR-LV4CQN48PC6/I5`.
It produces a VGA RGB565 camera pattern at 30 frames per second, then captures,
stores and replays it at 640×480 and 60 Hz. The image contains color bars, a moving
vertical marker and an eight-pixel-wide row signature on the right edge.

## Build and program

1. Open `synthetic_camera_hdmi.gprj` in Gowin EDA V1.9.11.03 Education.
2. Run **Synthesize** and **Place & Route**. The project selects top
   `synthetic_camera_hdmi_top`, placement algorithm 0 and routing algorithm 1.
   The equivalent command is `gw_sh build.tcl`. The output is
   `impl/pnr/synthetic_camera_hdmi.fs`.
3. Connect the Tang Nano 4K by USB and select the board in Gowin Programmer.
   For an initial run, select **SRAM Program** and program the `.fs` file.
   The release ZIP also contains the compiled `.fs` in `bitstream/`.
4. Connect the board's HDMI output to the TV and select that input. The pattern
   starts automatically after the PLLs lock and HyperRAM calibrates. S2/KEY2
   restarts the design. The onboard LED is off at initialization, flashes
   while complete frames are displayed, and stays on if an error is detected.

Only the onboard 27 MHz oscillator is used. Video on the HDMI connector uses
DVI-compatible TMDS at 25.2 MHz pixel clock and 126 MHz serializer clock.
The active 640×480 raster uses 800×525 total pixels, negative HSYNC and VSYNC,
and a 60 Hz nominal refresh. Each new 30 fps image is shown twice.

## Data path

1. **DVP source.** 24 MHz free-running PCLK, active-high VSYNC over the frame,
   active-high HREF for 1,280 clocks per line, RGB565 most significant byte
   first, data launched on the falling edge. The 1,600 × 500 byte-clock raster
   produces one new frame every 800,000 PCLKs. The marker changes each frame.
2. **Capture and input FIFO.** The receiver reserves a slot on the VSYNC edge.
   It packs two pixels per 32-bit word and crosses into the memory user domain
   through a 1,024-word Gray-pointer FIFO. If no slot is free, the receiver skips
   the whole frame. On overflow or malformed input, it preserves the complete
   words collected before the fault and the writer pads the rest with black
   pixels. The DVP source keeps its own timing.
3. **HyperRAM.** The checked-in Gowin wrapper matches the original camera
   project's file byte for byte. It runs with the original 24 MHz reference,
   96 MHz memory clock and 48 MHz user clock. The scheduler serializes BL32
   transactions, waits at least 21 user clocks between commands, and grants
   two reads per write under contention. One burst contains eight 32-bit words.
4. **Frame ownership and replay.** Four slots live in HyperRAM at user
   addresses 0, 307200, 614400 and 921600. Each slot contains 614,400 bytes.
   Ownership changes only after the writer commits the full slot and the
   previous display stream is drained. The reader reserves space for the
   entire burst in a 512-word output FIFO. It prefetches during vertical
   blanking, before the next scan starts.
5. **HDMI.** The raster runs from its pixel clock. It holds the input frame
   until the active area starts and converts RGB565 to RGB888 for TMDS.
   If a pixel is unavailable mid-scan, it blanks the rest of that scan and
   drains the interrupted stream before starting again at a frame boundary.
   Blue carries HSYNC and VSYNC control symbols.

The four 8-bit counters on `camera_hdmi_pipeline` report frames offered,
skipped, written and displayed, modulo 256. The displayed count includes
replays. The pipeline also exposes source, memory and video fault signals.
The LED combines the fault categories for the board-level build.

For a real sensor, use its PCLK, VSYNC, HREF and data at the same DVP input
of `camera_hdmi_pipeline`. Synchronize reset release to the sensor PCLK.
Use the repo's GC0308 SCCB setup to select RGB565 and the existing active-high
sync convention. Camera pin constraints and SCCB setup belong in the future
camera top level. The memory and display pipeline use the same ports.

## Verification

Run `./sim/run.sh` with GHDL for the complete-frame and fault regressions.
The memory simulation models the documented user-port contract. Physical
HyperRAM calibration and TV link lock require the board. See [WORK_LOG.md](WORK_LOG.md)
for design decisions, tests and references.
