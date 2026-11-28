# Initial Integration Audit

Date: 2026-11-28
Target branch: `feature/gc0308-hyperram-hdmi`

## 1. Source baselines inspected

### GC0308 + HyperRAM baseline
Source: `gowin_cameradrive/` on `main`.

Relevant files:
- `src/Camera_HyperRAM_OneFrame.vhd`
- `src/camera_interface.vhd`
- `src/rgb565_frame_packer.vhd`
- `src/gowin_hyperram_read_adapter.vhd`
- `src/hyperram_line_reader.vhd`
- `src/hyperram_line_readout.vhd`
- `src/hyper_ctrl.cst`
- `src/hyper_ctrl.sdc`
- Gowin-generated HyperRAM and PLL IP in the same project.

Observed camera format:
- GC0308 DVP interface: 8-bit data, PCLK, VSYNC, HSYNC.
- Camera configuration includes register `0x24 = 0xA6` for RGB565.
- The capture path emits the two RGB565 bytes per pixel.
- The frame packer combines four consecutive bytes into one 32-bit word (two pixels).
- The HyperRAM user-side data path is 32-bit; the documented write organization uses 8-word bursts.

### Sipeed HDMI baseline
Source: `references/sipeed_tangnano4k/camera_hdmi/` on `main`, copied unchanged to `camera_hdmi_reference/` in this project.

Relevant structure:
- `video_top.v`: top-level camera/frame-buffer/video/HDMI integration.
- `video_frame_buffer/`: frame-buffer and memory-side data path.
- `hyperram_memory_interface/`: Sipeed HyperRAM controller IP.
- `syn_code/syn_gen.v`: output video timing and memory read-enable generation.
- `dvi_tx/dvi_tx.v`: DVI/TMDS output.
- `ov2640/`: sensor-specific OV2640 configuration, not reusable as-is for GC0308.

## 2. Data-path model to preserve

The Sipeed example's broad data path is:

`camera DVP capture -> frame-buffer input -> HyperRAM -> frame-buffer readout -> output timing/DE -> RGB -> DVI/TMDS`

For this project, the sensor-specific OV2640 configuration/capture must be replaced by the known GC0308 RGB565 path. The HyperRAM write/read boundary and video output timing must be reconciled at their actual interfaces; matching signal names is not sufficient.

## 3. Pin and constraint findings

The existing GC0308 project constraints assign:
- `clk8`: pin 35
- `uart_tx_o`: pin 32
- GC0308 XCLK: pin 33
- GC0308 SCL/SDA: pins 44/46
- GC0308 VSYNC/HSYNC/PCLK: pins 43/42/41
- GC0308 data[7:0]: pins 22, 21, 17, 19, 20, 18, 16, 23
- KEY1/KEY2: pins 14/15

The Sipeed camera-HDMI constraints assign:
- TMDS clock positive: pin 28
- TMDS data[0] positive: pin 30
- TMDS data[1] positive: pin 32
- TMDS data[2] positive: pin 35
- camera XCLK: pin 33
- camera SCL/SDA: pins 44/46
- camera VSYNC/HREF/PCLK: pins 43/42/41
- camera PIXDATA[7:0] overlaps the GC0308 data pin set; PIXDATA[8:9] are extra OV2640-side inputs.

Consequences:
- The Sipeed TMDS data pins 32 and 35 conflict with the old UART and clk8 assignments.
- The GC0308 8-bit data bus must replace the Sipeed 10-bit PIXDATA interface.
- The Sipeed constraints' `DRIVE=8` setting on TMDS ports is rejected by the current Gowin tool in the reported build.
- The bank-voltage warnings on PIXDATA[8:9] are consistent with carrying OV2640-specific extra pins into the GC0308 top. Those ports and constraints should not be retained.

Do not blindly merge the two .cst files. The final top-level clock source, UART retention/removal, and every shared pin must be resolved together.

## 4. Reported Verilog diagnostics

- `EX3628`: `key_flag` is declared as an ANSI output port and redeclared as `reg key_flag` inside the module. Fix the port declaration style once the module is retained.
- `EX3801`: `count_ms`, `count_20ms`, and `count_500ms` are body-level parameters in the legacy key module; move/declare them consistently with the chosen Verilog language style.
- `EX3670`: 16-bit timing constants are connected to 12-bit formal ports; make the timing interface widths consistent.
- `EX3791`: several expressions are wider than their destinations; inspect intended truncation rather than silencing the warnings.
- `EX1998` / `EX0211`: HyperRAM IP reports undriven output bits. Check the exact generated-IP port widths and connections; do not assume these are harmless.
- `CT1108`: `DRIVE=8` is illegal for the cited TMDS ports in the current Gowin flow.
- `CT1136` / `PR2042`: bank VCCIO conflicts are reported for PIXDATA[8:9].
- `PR0003`: two IOBUFs remain unplaced. The bank/pin conflicts must be resolved before treating this as a pure placement-capacity issue.

## 5. Integration guardrails

1. Keep the upstream Sipeed snapshot immutable.
2. Keep GC0308 register configuration and RGB565 byte ordering sourced from the tested project.
3. Reconcile the HyperRAM controller interface, burst semantics, command cadence, address stride, and read latency before connecting the display reader.
4. Verify that the chosen display mode's active dimensions and pixel clock match the frame geometry and readout bandwidth.
5. Review CDC/reset crossings between camera PCLK, HyperRAM user clock, and HDMI pixel clock.
6. Rebuild with Gowin EDA and validate on hardware; this audit is source-level only and is not a synthesis or hardware sign-off.

## 6. Open integration decision

The old GC0308 project uses pin 35 for `clk8` and pin 32 for UART TX, while the Sipeed HDMI reference uses those same pins for TMDS data. The HDMI version therefore needs an explicit decision about the board clock source and whether UART remains as a debug output. This must be settled before finalizing the top-level ports and constraints.
