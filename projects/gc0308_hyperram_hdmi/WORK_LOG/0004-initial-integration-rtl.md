# Work Log 0004 — Architecture Decision and Initial RTL Integration

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Architecture decision

Selected the Sipeed Video Frame Buffer + its paired 159 MHz / burst-128 HyperRAM controller for the continuous live HDMI path. The GC0308 camera configuration/capture remains based on the existing project, but its custom burst-32 writer and UART-oriented line readout are not instantiated in this integrated top.

Reasoning:
- the target is continuous camera-to-HDMI video, not a one-frame UART dump;
- Sipeed's protected VFB already provides multi-frame pointer management, input/output line buffering and a paired command interface;
- its 159 MHz / burst-128 controller has a published-efficiency estimate around 235.32 MB/s, versus around 80.64 MB/s for the existing GC 96 MHz / burst-32 configuration;
- 30fps 640x480 RGB565 input plus 60Hz display needs about 55.296 MB/s payload before overhead;
- the existing GC line reader waits for line-consumption acknowledgement and is UART-oriented, so a live 74.25 MHz output would require a substantial read-scheduler redesign.

The original GC HyperRAM implementation remains untouched as a reference/fallback. No claim is made that the Sipeed controller has been board-validated in this integrated build.

## RTL/project files added

- Copied camera_interface.vhd and i2c_master_nack.vhd into the project.
- Added G_CONTINUOUS_CAPTURE to the local camera-interface copy. Its default remains one-shot; the new wrapper enables continuous capture and re-arms after a damaged frame at the next VSYNC inactive interval.
- Updated the local I2C component declaration/instantiation to include its generics and debug/ACK-count outputs.
- Added gc0308_camera_stream.vhd as a fixed-generic wrapper for mixed-language integration.
- Added gc0308_rgb565_to_vfb.v: byte pairing on falling PCLK edge, divide-by-2 pixel clock, 8-entry dual-clock FIFO, Gray-coded pointers, VSYNC transition markers and EOL markers. The VFB receives a continuous 640-pixel DE run per line.
- Added video_top.v using GC0308 + Sipeed VFB/HyperRAM + 720p60 TMDS; removed OV2640-specific camera logic, test pattern selection and UART path.
- Added project-local TMDS PLL wrapper/config: divider16 produces 23.203125 MHz from 371.25 MHz for GC0308 XCLK. This needs Gowin IP regeneration/verification.
- Added Gowin project file, initial pin constraints, SDC clocks and adapter unit testbench/run script.

## Clock/pin findings

- The Sipeed PLL wrapper selects DYN_SDIV_SEL=30; actual CLKOUTD is 371.25/30 = 12.375 MHz, despite the .ipc target 12.5 MHz and a source comment mentioning 24 MHz.
- The integrated PLL wrapper selects divider16: 371.25/16 = 23.203125 MHz. This is close to the GC0308's 24 MHz VGA operating point but still requires tool and board verification.
- Pin45 is the 27 MHz board reference; TMDS lanes use pins32/35, so the old UART TX and 8 MHz reference clock are omitted. GC0308 camera pins are retained.
- HyperRAM pins are auto-placed by the Gowin IP; the previous PNR report gives the expected mapping recorded in constraints README. The new PNR report must match before programming.

## Simulation and verification status

- Adapter testbench covers two 640-pixel lines with different blanking lengths, RGB565 byte order, continuous DE, VSYNC markers and FIFO error flags.
- The testbench and script are written but not run; Icarus Verilog is not installed in this execution environment.
- No GHDL analysis, Gowin compile, synthesis, P&R, timing closure or board test was run.
- No IP regeneration has been run; the custom PLL wrapper is not yet tool-validated.

## Next steps

1. Run sim/run_pixel_adapter_tb.sh with Icarus; fix any syntax/functional failures.
2. Open the Gowin project, regenerate/validate the PLL and confirm mixed-language and IP wrapper compatibility.
3. Compile/synthesize/P&R; inspect warnings, clock reports, CDC paths and HyperRAM pin placement.
4. Test camera configuration, byte order, VSYNC/HSYNC, FIFO flags and stable HDMI output on board.
