# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0006-pclk-sync-and-status-review.md

## Goal

Continuous GC0308 RGB565 camera capture -> HyperRAM frame buffer -> Tang Nano 4K HDMI/DVI-TMDS output, with persistent engineering logs and recovery state.

## Architecture decision

The integrated live-video path uses:
- GC0308 configuration and continuous DVP capture derived from the existing gowin_cameradrive source;
- a project-local byte-to-RGB565 adapter with an 8-entry dual-clock FIFO, VSYNC control markers and end-of-line markers;
- Sipeed's protected Video Frame Buffer and its matching 159 MHz / burst-128 HyperRAM controller;
- Sipeed's 720p60 timing and TMDS output chain.

The existing GC custom 96 MHz / burst-32 HyperRAM writer/readout is preserved as a reference but is not instantiated in the live HDMI top. Its current line reader/serializer is UART-oriented and line-acknowledged; adapting it for live 74.25 MHz output would require a separate read scheduler and arbitration design.

## Current repository state

- Complete immutable Sipeed camera_hdmi_reference/ snapshot preserved.
- src/gc0308_camera_interface.vhd: copied camera interface with optional continuous capture; default generic remains one-shot.
- src/i2c_master_nack.vhd: copied SCCB/I2C engine.
- src/gc0308_camera_stream.vhd: fixed-generic VHDL wrapper; camera XCLK generic is 23,203,125 Hz.
- src/gc0308_rgb565_to_vfb.v: 8-bit byte pairer, /2 Gowin pixel clock, 8-entry dual-clock FIFO, VSYNC control markers, EOL markers and sticky error flags.
- src/video_top.v: GC0308 + Sipeed VFB/HyperRAM + 720p60 TMDS top; OV2640 and UART paths are not used.
- ip/GC0308_TMDS_PLLVR.v/.ipc: project-local PLL divider 16, intended camera XCLK 23.203125 MHz.
- project/gc0308_hyperram_hdmi.gprj: project file for GW1NSR-LV4CQN48PC6/I5.
- constraints/gc0308_hyperram_hdmi.cst/.sdc: initial pin and clock constraints.
- sim/tb_gc0308_rgb565_to_vfb.v: two-line adapter testbench and run script.

## Verified facts and design assumptions

- GC0308 SCCB address 0x21; RGB565 register 0x24=0xA6 (dedicated readback state); P0:0x25=0x0F enables DVP outputs; P0:0x26=0x03 gives high-valid line/frame signals with low-active VSYNC pulse; P0:0x28=0x00 selects divide-by-one; geometry 640x480 from window 648x488; 1280 bytes/line.
- Camera-interface capture output is registered in cam_pclk domain; adapter consumes bytes on the falling edge. The previous MATLAB decoder assumes first byte is RGB565 MSB; the new adapter preserves that project convention.
- VFB requires negative-polarity VSYNC and continuous DE within a line. The adapter puts VSYNC transitions and EOL markers through the same FIFO as pixel data.
- Sipeed HyperRAM: W956x8MKY, x8 DQ, 159 MHz, burst128, user clock79.5 MHz.
- Gowin published efficiency estimates: burst128 ~74%, burst32 ~42%. Estimated effective throughput: Sipeed ~235.32 MB/s; GC custom path ~80.64 MB/s.
- 640x480 RGB565 at30fps input +60Hz output requires about55.296 MB/s aggregate payload before overhead.
- The original Sipeed TMDS PLL wrapper uses divider30 for CLKOUTD: 371.25/30=12.375 MHz, despite the .ipc target of12.5 MHz. The new wrapper uses divider16: 371.25/16=23.203125 MHz.
- The new camera XCLK is close to, but not exactly, the GC0308's 24 MHz reference operating point. P0:0x28=0 selects divide-by-one; actual PCLK and frame rate must still be measured. P0:0x26[5:4] are clear, so verify PCLK continuity around VSYNC transitions.
- Existing GC project PNR report's expected HyperRAM pins: CK P1-13, CK_N P1-14, CS_N P1-15, RESET_N P1-22, DQ[0..7] P1-19/18/17/16/10/9/8/7, RWDS P1-6. New PNR report must match.
- The adapter simulation does not model PCLK gating around VSYNC; add/perform that check after measuring the sensor's actual PCLK behavior.
- No simulation, Gowin compile, synthesis, P&R or board test has been run in this environment.

## Next actions (ordered)

1. Run sim/run_pixel_adapter_tb.sh with Icarus Verilog; fix any functional/syntax issues.
2. Open project/gc0308_hyperram_hdmi.gprj in Gowin 1.9.11.03. Resolve mixed-language/elaboration issues.
3. Regenerate/validate GC0308_TMDS_PLLVR in Gowin IP generator for the exact device/package; verify 371.25 MHz serial and 23.203125 MHz camera output.
4. Run Gowin compile, synthesis and P&R. Inspect all warnings, timing and CDC reports.
5. Confirm HyperRAM auto-placed pins match the baseline PNR mapping and all I/O bank voltages/standards.
6. On board, verify SCCB config pass, VSYNC/HSYNC polarity, 1280 bytes/line, RGB565 byte order, FIFO error flags and stable HDMI output.
7. Measure actual frame rate and memory/frame-buffer behavior; append evidence.

## Recovery rules

- Start from this file, then read the latest numbered work-log entry.
- Preserve all upstream/reference snapshots.
- Never claim simulation, compile, P&R or board success without actual logs/observations.
- Append a new numbered work-log entry after each meaningful work session and update this file in the same commit.
