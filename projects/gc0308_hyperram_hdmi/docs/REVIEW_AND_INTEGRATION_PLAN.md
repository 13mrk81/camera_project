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
- TMDS serial PLL configured for 371.25 MHz and a derived 74.25 MHz pixel clock; the same PLL's divided output is configured for 12.5 MHz and is wired to camera XCLK in the reference top. The source comment calling this 24 MHz does not match the checked PLL configuration.

The original camera path is OV2640-specific. It instantiates `OV2640_Controller` and derives a 16-bit value from a 10-bit bus. Neither the OV2640 register table nor the 10-bit RAW camera expression is suitable for GC0308.

The Sipeed `Video_Frame_Buffer_Top` implementation is protected/encrypted. Its public wrapper exposes the interface but does not expose the internal scheduling, FIFO CDC, arbitration or overflow handling. Treat it as a black-box IP boundary and verify behavior using its documented interface and simulation/board observations where possible.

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

The Sipeed top's input clock pin 45 is the board 27 MHz clock, not the GC0308 project's 8 MHz clock on pin 35. Its camera XCLK is 12.5 MHz according to the checked PLL configuration, while the existing GC0308 project derives 24 MHz from 8 MHz. The final design must use one coherent clock tree and regenerate/verify PLL configurations; the 12.5 MHz Sipeed XCLK must not be reused as if it met the existing GC0308 clock requirement. Do not merely merge the two constraint files. TMDS drive-strength constraints in the Sipeed snapshot are also known to produce Gowin diagnostics in the existing environment; re-evaluate them against the exact device/package/tool version.

Clock domains that must be explicitly handled and constrained:
1. board reference clock / PLL outputs;
2. camera DVP PCLK;
3. HyperRAM user/DMA clock;
4. HDMI pixel clock;
5. HDMI serializer clock.

A CDC inventory and reset-release review are mandatory. The Sipeed frame-buffer IP's internal crossings cannot be inspected at RTL.

## 6. Data-width boundary

The Sipeed frame-buffer ingress is 16-bit pixel data, one active pixel per asserted `I_vin0_de` clock. GC0308 exposes an 8-bit byte stream. Therefore an adapter must pair the two sequential RGB565 bytes into one 16-bit pixel and generate one pixel-valid/de pulse per pair. This adapter is conceptually distinct from the existing four-byte-to-32-bit storage packer.

Before implementing the adapter, verify:
- which camera byte is the high byte and which is the low byte;
- whether the camera capture FSM's `pixel_byte_valid_sig` and data register are cycle-aligned at the module boundary;
- whether active-line and frame markers align with the first/last byte;
- how odd/short lines and reset during a partial pixel are handled.

The 32-bit word output from the existing packer must not be wired directly to a 16-bit video input.

## 7. First-order frame and bandwidth model

For 640 x 480 RGB565:
- pixels/frame = 307,200;
- bytes/frame = 614,400 (600 KiB);
- at 30 frames/s, one-way payload = 18.432 MB/s;
- at 60 frames/s, one-way payload = 36.864 MB/s.

If the design captures and displays one 640x480 frame for every 720p60 output frame, the ideal payload lower bound is approximately 36.864 MB/s for writes plus 36.864 MB/s for reads, or 73.728 MB/s aggregate before HyperRAM command overhead, refresh, arbitration gaps and FIFO margin. At 30 capture frames/s with 60 display refreshes/s, the corresponding ideal aggregate is 55.296 MB/s. These are arithmetic lower bounds, not measured controller throughput.

The 74.25 MHz HDMI pixel clock is not the average memory-read rate: the 640x480 read window is consumed in bursts within the 720p raster, so the output FIFO must absorb peak active-window demand and memory service jitter. The actual read-enable/window behavior must be checked in `syn_gen.v` and verified against FIFO depth and refill latency.

## 8. Integration alternatives to evaluate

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

### Decision status

**No option has been selected in this review.** The choice materially affects memory arbitration, frame buffering, clocking and verification. It must be made from interface-level evidence and the required display behavior, not by superficial signal matching.

Recommended next evidence-gathering tasks:
1. extract all public ports and exact clock/reset behavior of both HyperRAM IP wrappers;
2. compare the GC custom reader/writer transaction assumptions against Sipeed's frame-buffer command interface;
3. calculate active video read bandwidth for 640x480 input displayed in a 720p timing window, including blanking and refresh margins;
4. establish whether simultaneous capture and display are required or a one-frame capture-then-display mode is acceptable;
5. inspect board documentation for the pin-45 oscillator and all TMDS bank voltage/drive constraints.

## 9. Known inherited diagnostics / defects to resolve

The existing audit records these Sipeed source/tool diagnostics:
- Verilog redeclaration of `key_flag`;
- parameter declarations in the legacy key module that need consistent language treatment;
- width mismatches on timing constants and narrower ports;
- width truncation warnings requiring intent review;
- HyperRAM IP output width/undriven warnings;
- invalid TMDS `DRIVE=8` constraints in the reported Gowin flow;
- camera bus extra bits / bank-voltage warnings from the OV2640 10-bit port.

Also, the reviewed `video_top.v` references `sys_resetn` without an explicit declaration in the shown source. If the compiler treats this as an implicit net, it is still a fragile source defect and should be made explicit when deriving the new top. Do not silence warnings wholesale; correct widths and reset semantics.

## 10. Verification gates

| Gate | Required evidence | Status |
|---|---|---|
| Sensor byte order | GC0308 datasheet/config plus known-color capture | Open |
| Byte-to-pixel adapter | unit TB for byte pairing, valid, frame/line boundaries | Not started |
| Frame-buffer contract | wrapper port map, IP config and memory-IP compatibility review | Partially inspected |
| Clock/reset | clock tree, generated clocks, CDC/reset matrix, SDC review | Open |
| Memory bandwidth | measured/derived worst-case capture + display demand and arbitration margin | Open |
| RTL compile | Gowin elaboration/compile log without unresolved errors | Not run |
| Synthesis/P&R | Gowin reports, resource and timing closure | Not run |
| Board test | camera capture + stable HDMI image + frame integrity evidence | Not run |

## 11. Recovery instructions

On resuming work:
1. read `WORK_LOG/CURRENT_STATE.md`;
2. read the latest numbered entry under `WORK_LOG/`;
3. inspect the branch head and compare it with the commit recorded there;
4. continue only from the listed next actions;
5. append a new numbered log entry before/after each meaningful work session;
6. never infer that a tool or hardware test passed from source inspection alone.
