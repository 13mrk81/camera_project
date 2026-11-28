# Source Review and Integration Plan

Review date: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`  
Review type: repository/source audit. No Gowin synthesis, P&R or hardware test was run during this review.

## 1. Baselines and provenance

| Concern | Source of truth | What is reusable |
|---|---|---|
| GC0308 configuration and DVP capture | `gowin_cameradrive/src/camera_interface.vhd` on `main` | SCCB table, RGB565 readback check, sync-qualified byte capture |
| RGB565 byte packing | `gowin_cameradrive/src/rgb565_frame_packer.vhd` on `main` | Explicit byte order and frame accounting |
| Existing HyperRAM write/read path | `gowin_cameradrive/src/Camera_HyperRAM_OneFrame.vhd` and related RTL on `main` | Known project-specific writer, reader and FIFO interfaces; do not assume compatibility with Sipeed IP |
| HDMI timing and TMDS | `references/sipeed_tangnano4k/camera_hdmi/` on `main` | Output timing, DVI/TMDS encoder and board pin mapping after review |
| Sipeed video frame buffer | `video_frame_buffer/` in the Sipeed snapshot | 16-bit video input/output interface and its paired memory command interface; internals are protected |

The source snapshots under `camera_hdmi_reference/` are retained as read-only provenance. Do not edit those files as part of integration.

## 2. GC0308 capture facts

- DVP input: `cam_pclk`, `cam_vsync`, `cam_hsync`, `cam_pix_data[7:0]`.
- Camera XCLK source in the existing project: 24 MHz derived from the 8 MHz board reference.
- SCCB 7-bit address: `0x21`.
- RGB565 setting: page 0, register `0x24 = 0xA6`; the source also performs a dedicated readback check for this value.
- Capture geometry: 640 x 480; two bytes per pixel; 1280 active bytes per line.
- Capture FSM samples on the rising edge of `cam_pclk`; the selected configuration treats VSYNC and HSYNC as active high.
- `rgb565_frame_packer` groups bytes `b0,b1,b2,b3` as `{b0,b1,b2,b3}`, i.e. two RGB565 pixels per 32-bit word. This is the storage-oriented interface, not the 16-bit-per-pixel video-frame-buffer interface.

The exact RGB565 byte ordering at the sensor pins should still be confirmed against the GC0308 datasheet/configuration and a captured known-color frame. The packer comment defines the project's intended ordering but is not by itself a physical sensor validation.

## 3. Sipeed video path facts

The original Sipeed `video_top.v` has:
- 27 MHz input clock `I_clk`;
- 10-bit camera data `PIXDATA[9:0]`, `PIXCLK`, `VSYNC`, `HREF`;
- 16-bit frame-buffer ingress `I_vin0_data`, with `I_vin0_clk`, `I_vin0_vs_n`, and `I_vin0_de`;
- 32-bit memory data, 22-bit address, command/command-enable and 4-bit data mask;
- 16-bit frame-buffer output pixels;
- 720p output timing: 1650 total horizontal clocks, 750 total vertical lines, 1280 x 720 active output, and 640 x 480 read window;
- TMDS serial PLL configured for 371.25 MHz and a derived 74.25 MHz pixel clock; the same PLL's divided output is targeted at 12.5 MHz in the .ipc, but the generated wrapper selects divider 30, giving 371.25/30 = 12.375 MHz at camera XCLK. The source comment calling this 24 MHz does not match the actual divider.

The original camera path is OV2640-specific. It instantiates `OV2640_Controller` and derives a 16-bit value from a 10-bit bus. Neither the OV2640 register table nor the 10-bit RAW camera expression is suitable for GC0308. The GC0308 datasheet states up to 30 fps at VGA with a 24 MHz input clock; this is the expected maximum input frame rate for the first-order bandwidth model.

The Sipeed `Video_Frame_Buffer_Top` implementation is protected/encrypted. Its public wrapper exposes the interface but does not expose the internal RTL. The official Gowin Video Frame Buffer guide (IPUG769-2.0) documents the high-level structure: input line buffer, output line buffer, base-address/pointer control and an arbiter. In three-frame mode, the read pointer repeats an older frame when output is faster; the write pointer overwrites an old frame when input is faster. The detailed internal CDC and exact overflow behavior still cannot be established from the encrypted source.

**Critical video-input timing contract from IPUG769:** `I_vin0_vs_n` is negative polarity, and `I_vin0_de` must be continuous within each line; gaps inside a line are unsupported. `O_vout0_den` is delayed by two clocks relative to `I_vout0_de`.

## 4. HyperRAM configurations are materially different

| Parameter | GC0308 project | Sipeed camera-HDMI reference |
|---|---:|---:|
| Device | W956x8MKY | W956x8MKY |
| DQ width | 8 | 8 |
| User data width | 32 bits | 32 bits (frame-buffer wrapper) |
| Address width | 22 bits | 22 bits |
| Configured memory clock | 96 MHz | 159 MHz |
| Configured burst mode | 32 | 128 |
| Clock reference | 24 MHz PLL input to HyperRAM IP | 27 MHz board clock to PLL |

The same physical memory part does not imply compatible controller timing, burst semantics, command cadence, address units, initialization behavior or user-clock contract. Do not connect the GC0308 writer to the Sipeed controller, or the Sipeed frame buffer to the GC0308 controller, based only on matching signal widths.

The GC0308 project also has a custom writer/reader path and an asynchronous capture FIFO. Existing research notes establish that its synthetic and camera builds share the writer RTL after the source/packer boundary, but they also document that the writer has no write-side ready/accepted response. This is a verification limitation, not a reason to assume the Sipeed controller is safer.

## 5. Pin and clock reconciliation

| Function | GC0308 project | Sipeed HDMI reference | Conflict |
|---|---|---|---|
| Main reference clock | `clk8`, pin 35 | `I_clk`, pin 45, 27 MHz | Different clock sources/pins |
| UART TX | pin 32 | TMDS data[1], pin 32 | Yes |
| GC XCLK | pin 33 | XCLK, pin 33 | Shared function |
| Camera SCL/SDA | pins 44/46 | pins 44/46 | Shared |
| VSYNC/HSYNC/PCLK | pins 43/42/41 | pins 43/42/41 | Shared |
| Camera data[7:0] | pins 22,21,17,19,20,18,16,23 | same pins, but mapped as PIXDATA bits 0..7 in the reference | Compatible only after port remap |
| TMDS clock | not used | positive pin 28 | No conflict identified in current GC pin list |
| TMDS data[0] | not used | positive pin 30 | No conflict identified in current GC pin list |
| TMDS data[1] | UART pin 32 | positive pin 32 | Yes |
| TMDS data[2] | clock pin 35 | positive pin 35 | Yes |

The Sipeed top's input clock pin 45 is the board 27 MHz clock, not the GC0308 project's 8 MHz clock on pin 35. Its camera XCLK is 12.375 MHz from the generated divider (despite a 12.5 MHz target in the .ipc), while the existing GC0308 project derives 24 MHz from 8 MHz. The integrated project uses a project-local PLL wrapper with divider 16, targeting 23.203125 MHz (371.25/16), close to the GC0308's 24 MHz VGA operating point. This setting still requires IP regeneration/validation in Gowin. Do not merely merge the two constraint files. TMDS drive-strength constraints in the Sipeed snapshot are also known to produce Gowin diagnostics in the existing environment; re-evaluate them against the exact device/package/tool version.

Clock domains that must be explicitly handled and constrained:
1. board reference clock / PLL outputs;
2. camera DVP PCLK;
3. HyperRAM user/DMA clock;
4. HDMI pixel clock;
5. HDMI serializer clock.

A CDC inventory and reset-release review are mandatory. The Sipeed frame-buffer IP's internal crossings cannot be inspected at RTL.

See also [GC0308 DVP timing notes](GC0308_DVP_TIMING.md) for the register-level sync, window-size, divider and RGB565 byte-order interpretation.

## 6. Data-width boundary

The Sipeed frame-buffer ingress is 16-bit pixel data, one active pixel per asserted I_vin0_de clock. GC0308 exposes an 8-bit byte stream. The existing four-byte-to-32-bit storage packer is not used in this video path.

The project-local adapter in src/gc0308_rgb565_to_vfb.v:
- consumes the registered byte data/valid pair on the falling edge of cam_pclk;
- pairs bytes as {first_byte, second_byte}, matching the order assumed by the existing RGB565 packer;
- generates a free-running cam_pclk/2 pixel clock using Gowin CLKDIV;
- writes 16-bit pixels to an 8-entry dual-clock FIFO with Gray-coded pointers;
- inserts VSYNC transition control markers and end-of-line markers into the same FIFO as pixel data;
- generates continuous DE from the buffered pixel stream, exactly one pixel per VFB input clock, and preserves VSYNC alignment despite FIFO latency;
- reports odd-byte, FIFO-overflow and FIFO-underflow conditions.

The line markers are derived from camera_interface line_byte_count_o; the final byte count is 1280 for a 640-pixel RGB565 line. VSYNC transitions are serialized into the same FIFO so the negative-polarity sync signal is delayed with the pixels rather than being independently delayed by a guessed number of clocks.

The adapter testbench drives two 640-pixel lines with different blanking lengths and checks byte order, contiguous DE, line boundaries, VSYNC markers and FIFO error flags. It has been written but not run. The actual GC0308 byte order, VSYNC polarity and 1280-byte line length still require datasheet/board confirmation.

## 7. First-order frame and bandwidth model

For 640 x 480 RGB565:
- pixels/frame = 307,200;
- bytes/frame = 614,400 (600 KiB);
- at 30 frames/s, one-way payload = 18.432 MB/s;
- at 60 frames/s, one-way payload = 36.864 MB/s.

If the design captures and displays one 640x480 frame for every 720p60 output frame, the ideal payload lower bound is approximately 36.864 MB/s for writes plus 36.864 MB/s for reads, or 73.728 MB/s aggregate before HyperRAM command overhead, refresh, arbitration gaps and FIFO margin. At 30 capture frames/s with 60 display refreshes/s, the corresponding ideal aggregate is 55.296 MB/s. These are arithmetic lower bounds, not measured controller throughput.

The 74.25 MHz HDMI pixel clock is not the average memory-read rate: the 640x480 read window is consumed in bursts within the 720p raster, so the output FIFO must absorb peak active-window demand and memory service jitter. The actual read-enable/window behavior must be checked in `syn_gen.v` and verified against FIFO depth and refill latency.

### Published HyperRAM bandwidth efficiency

Gowin IPUG944-2.1E publishes nominal bandwidth efficiencies of 74% for burst 128, 59% for burst 64, 42% for burst 32 and 26% for burst 16. With an x8 HyperRAM and DDR transfer, the first-order estimates are:

| Existing configuration | Theoretical bandwidth | Published efficiency | Estimated effective bandwidth |
|---|---:|---:|---:|
| Sipeed: 159 MHz, burst 128 | 2.544 Gbit/s (318 MB/s) | 74% | 1.88256 Gbit/s (235.32 MB/s) |
| GC0308: 96 MHz, burst 32 | 1.536 Gbit/s (192 MB/s) | 42% | 645.12 Mbit/s (80.64 MB/s) |

For 30 fps camera input plus 60 Hz display of the 640x480 window, the aggregate payload is 55.296 MB/s. The GC0308 configuration's published-efficiency estimate leaves about 25.344 MB/s (31.4% of estimated capacity) of headroom. If both input and display were 60 fps, demand rises to 73.728 MB/s and the estimate leaves only 6.912 MB/s (8.6% of estimated capacity). The Sipeed configuration has substantially more nominal bandwidth margin.

These are estimates based on Gowin's published efficiency figures, not measured throughput on this board. Actual efficiency depends on command spacing, refresh, read/write arbitration and video utilization.

### HyperRAM user-interface semantics

IPUG944-2.1E specifies:
- `cmd=0` for read and `cmd=1` for write; `cmd_en` is active high;
- user data width is `4 * DQ_WIDTH` (32 bits for x8 DQ);
- `clk_out` is the user clock at half the memory clock;
- the user address is a word address (16-bit word units), and consecutive burst addresses advance by `Burst Mode / 2`;
- minimum command interval at memory frequencies up to 166 MHz is 19 user clocks for burst 32 and 43 user clocks for burst 128.

This confirms the existing GC0308 project's address stride of 16 for burst mode 32, and its configured command interval of 21 user clocks exceeds the documented 19-cycle minimum. It also shows that the Sipeed frame-buffer burst length 128 must be paired with its matching HyperRAM controller configuration; its address progression and command cadence are not the GC project's burst-32 contract.

## 9. Integration alternatives to evaluate

### A. Keep the Sipeed Frame Buffer + its paired HyperRAM controller

Advantages:
- preserves the existing Sipeed video path and its intended command/read/write contract;
- provides the 16-bit video ingress and output-side FIFO interface expected by `syn_gen`;
- avoids replacing a multi-frame display buffer with a custom one-frame reader.

Costs/risks:
- changes the HyperRAM controller configuration from the already-used GC0308 project's 96 MHz / burst-32 IP to Sipeed's 159 MHz / burst-128 IP;
- moves the design away from the user's existing GC0308 storage controller and requires independent validation of the paired IP on the board;
- protected frame-buffer internals remain opaque.

### B. Keep the existing GC0308 HyperRAM controller and custom storage path

Advantages:
- reuses the existing GC0308 capture/storage implementation and its known pin/clock setup;
- minimizes changes to the already-developed sensor-to-memory path.

Costs/risks:
- requires replacing/adapting Sipeed's frame-buffer/memory request path with a display reader compatible with the GC controller;
- must provide a robust arbitration/read scheduling policy while capture writes and HDMI reads share HyperRAM;
- existing custom writer/read path is not equivalent to Sipeed's frame-buffer IP and needs throughput/latency validation;
- existing camera writer has no explicit write acceptance/ready feedback.

### Selected integration architecture

Working architecture selected for continuous camera-to-HDMI operation:

- Keep the GC0308 SCCB register table, RGB565 configuration/readback and DVP capture logic as the sensor source of truth.
- Use the Sipeed Video Frame Buffer together with its matching 159 MHz / burst-128 HyperRAM controller. Do not connect the GC custom burst-32 writer to this frame buffer.
- Use a project-local camera-interface copy with a new G_CONTINUOUS_CAPTURE generic. The default in the copied source remains one-shot; the integrated wrapper enables continuous capture and re-arms at the next frame after a damaged frame.
- Convert the GC0308 8-bit byte stream to 16-bit RGB565 pixels with the line FIFO adapter described in Section 6.
- Keep the Sipeed 720p60 timing/TMDS output chain, but remove its OV2640 controller, 10-bit camera path and test-pattern/key-selection logic.
- Use the 27 MHz board reference on pin 45. TMDS uses pins 28/30/32/35, so the old UART TX on pin 32 and 8 MHz clock on pin 35 are intentionally not used in this HDMI build.

Rationale: this project is a live video path, not a one-frame UART readout. The existing GC custom readout is line-acknowledged and UART-oriented; adapting it to 74.25 MHz HDMI would require replacing its read scheduling and arbitration. The Sipeed frame buffer already provides multi-frame pointer management, line buffering and memory arbitration, and its paired burst-128 controller has much larger nominal bandwidth margin. The GC controller remains an untouched reference/fallback, not part of this integrated top.

#### Initial clock plan

| Clock | Target | Source/use |
|---|---:|---|
| Board reference | 27 MHz | Tang Nano 4K pin 45 |
| HyperRAM memory clock | 159 MHz | Sipeed GW_PLLVR |
| HyperRAM user/DMA clock | 79.5 MHz | HyperRAM IP output |
| TMDS serializer | 371.25 MHz | Sipeed TMDS PLL |
| HDMI pixel | 74.25 MHz | TMDS serializer / 5 |
| GC0308 XCLK | 23.203125 MHz | TMDS PLL output divider 16 |
| GC0308 DVP PCLK | provisionally 23.203125 MHz | sensor output; verify on board |
| VFB camera pixel clock | DVP PCLK / 2 | Gowin CLKDIV plus pixel FIFO |

The project-local PLL wrapper selects DYN_SDIV_SEL=16, yielding 371.25/16 = 23.203125 MHz. The matching .ipc targets 23.2 MHz with 1% tolerance. This is an intentional configuration change from the Sipeed reference and must be regenerated/validated by Gowin IP Generator before treating the frequency as verified.

#### Project files created

- src/video_top.v: integrated top using GC0308, Sipeed frame buffer/HyperRAM and HDMI/TMDS.
- src/gc0308_camera_interface.vhd: project-local camera interface copy with continuous-capture generic and I2C component generic/port cleanup.
- src/gc0308_camera_stream.vhd: fixed-generic VHDL wrapper for the mixed-language top.
- src/i2c_master_nack.vhd: project-local copy of the SCCB/I2C engine.
- src/gc0308_rgb565_to_vfb.v: byte-to-pixel, VSYNC/EOL marker FIFO adapter.
- ip/GC0308_TMDS_PLLVR.v and .ipc: project-local PLL wrapper/configuration.
- project/gc0308_hyperram_hdmi.gprj: project for GW1NSR-LV4CQN48PC6/I5.
- constraints/gc0308_hyperram_hdmi.cst and .sdc: initial pin/clock constraints.
- sim/tb_gc0308_rgb565_to_vfb.v: adapter testbench; sim/run_pixel_adapter_tb.sh is the run script.

The HyperRAM pins are not hard-coded in the new .cst; the Gowin IP auto-places them in the existing baseline. The previous GC project PNR report shows the expected mapping (CK P1-13, CK_N P1-14, CS_N P1-15, RESET_N P1-22, DQ[0..7] P1-19/18/17/16/10/9/8/7, RWDS P1-6). The new project's PNR report must be checked against this mapping before programming.

## 10. Known inherited diagnostics / defects to resolve

The existing audit records these Sipeed source/tool diagnostics:
- Verilog redeclaration of `key_flag`;
- parameter declarations in the legacy key module that need consistent language treatment;
- width mismatches on timing constants and narrower ports;
- width truncation warnings requiring intent review;
- HyperRAM IP output width/undriven warnings;
- invalid TMDS `DRIVE=8` constraints in the reported Gowin flow;
- camera bus extra bits / bank-voltage warnings from the OV2640 10-bit port.

Also, the reviewed `video_top.v` references `sys_resetn` without an explicit declaration in the shown source. If the compiler treats this as an implicit net, it is still a fragile source defect and should be made explicit when deriving the new top. Do not silence warnings wholesale; correct widths and reset semantics.

## 11. Verification gates

| Gate | Required evidence | Status |
|---|---|---|
| Sensor byte order | GC0308 datasheet/config plus known-color capture | Open |
| Byte-to-pixel adapter | unit TB for byte pairing, valid, frame/line boundaries, VSYNC marker alignment | RTL/TB written; not run |
| Frame-buffer contract | wrapper port map, IP config and memory-IP compatibility review | Reviewed; integrated top written |
| Clock/reset | clock tree, generated clocks, CDC/reset matrix, SDC review | Initial clock plan/SDC written; not tool-validated |
| Memory bandwidth | measured/derived worst-case capture + display demand and arbitration margin | Open |
| RTL compile | Gowin elaboration/compile log without unresolved errors | Not run |
| Synthesis/P&R | Gowin reports, resource and timing closure | Not run |
| Board test | camera capture + stable HDMI image + frame integrity evidence | Not run |

## 12. Recovery instructions

On resuming work:
1. read `WORK_LOG/CURRENT_STATE.md`;
2. read the latest numbered entry under `WORK_LOG/`;
3. inspect the branch head and compare it with the commit recorded there;
4. continue only from the listed next actions;
5. append a new numbered log entry before/after each meaningful work session;
6. never infer that a tool or hardware test passed from source inspection alone.
