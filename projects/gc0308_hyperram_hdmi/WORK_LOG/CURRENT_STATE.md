# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0020-hyperram-frequency-range-clarification.md

## Required baseline

Use `main/gowin_cameradrive` for GC0308 configuration/capture, RGB565 packing, original HyperRAM writer and original HyperRAM memory IP. Do not use Sipeed's OV2640 camera/VDMA/Video Frame Buffer integration as the design baseline.

Use Sipeed's `hdmi_720p` only as a reference for SVO encoding and TMDS serialization/output.

## Confirmed board clock/pin plan

| Signal | Pin | Frequency / role |
|---|---:|---|
| `clk8` | 10 | 8 MHz original system reference |
| `hdmi_ref_clk` | 45 | 27 MHz HDMI reference |
| `cam_clk` | 33 | 24 MHz camera XCLK |
| HDMI TMDS clock | 28/27 | differential pair |
| HDMI data 0 | 30/29 | differential pair |
| HDMI data 1 | 32/31 | differential pair |
| HDMI data 2 | 35/34 | differential pair |
| GC0308 SCCB | 44/46 | SCL/SDA |
| GC0308 sync/PCLK | 43/42/41 | VSYNC/HSYNC/PCLK |
| GC0308 data | 22,21,17,19,20,18,16,23 | D[0..7] |
| Trigger/reset | 14/15 | active-low controls |

No LED top-level port or pin assignment is retained.

## Clock resource feasibility (blocking top-level integration)

The board has only two PLLs. The existing design uses both (8 -> 24 MHz camera/control, then 24 -> 96 MHz HyperRAM). The Sipeed HDMI reference uses a 27 -> 125.875 MHz PLL plus CLKDIV /5 to generate 25.175 MHz pixel clock. Adding that PLL as a third resource is not feasible.

A candidate to investigate is retaining PLL #1 for 8 -> 24 MHz and repurposing PLL #2 to 27 -> 125.875 MHz, using CLKDIV /5 for the HDMI pixel clock and the high-speed PLL output for HyperRAM. This requires regenerating the HyperRAM IP: the current IP is explicitly configured for 96 MHz. Do not simply feed 125.875 MHz into the existing 96 MHz IP. See WORK_LOG/0015-clock-resource-feasibility.md.

## Current branch implementation

- `hdmi_core/svo_enc.v`: imported SVO encoder; four-entry control FIFO now uses extended 3-bit pointers and explicit full detection.
- `hdmi_core/svo_stream_tx.v`: RGB888 stream-to-SVO/TMDS wrapper with pixel-domain reset release qualified by PLL lock.
- `rgb565_fifo_stream.vhd`: two-pixels-per-word RGB565 FIFO unpacking, RGB888 expansion, ready/valid and SOF.
- `hyperram_frame_reader.vhd`: continuous sequential HyperRAM burst reader with FIFO occupancy throttling.
- `hyperram_line_reader.vhd`: retained as UART-era reference; do not connect it as the HDMI frame source.

## Critical assumptions still unverified

1. One accepted HyperRAM read command returns exactly eight 32-bit data beats.
2. Address stride 16 is correct for the generated Gowin HyperRAM IP in read mode.
3. The adapter's 21-cycle command interval is valid under continuous reads.
4. FIFO occupancy synchronization and safety margin prevent overflow while bursts are in flight.
5. The selected SVO mode, pixel clock and HDMI PLL configuration match the actual output timing.
6. The stream source supplies exactly one frame of pixels and holds each pixel stable until the SVO ready handshake.

## Not yet completed

- Extract the original camera capture and HyperRAM writer into a UART-free HDMI top-level.
- Connect the original HyperRAM memory IP to the continuous frame reader.
- Instantiate the output async FIFO and connect it to `rgb565_fifo_stream`.
- Generate/import the HDMI PLL and Gowin project manifest.
- Add directed testbenches for the reader, pixel adapter and SVO encoder; run simulation and Gowin compilation.
- Run synthesis, P&R, timing/CDC review and physical board validation.

**This branch is not build-ready yet.** No simulation, synthesis, P&R or board test has been claimed.


## 30 fps target (2026-11-28)

- Required output: 640x480 RGB565 source, 30 fps; HDMI output uses 25.175 MHz pixel timing.
- Payload: 614,400 bytes/frame; 18.432 MB/s per memory direction; 36.864 MB/s ideal aggregate for one write plus one read per frame.
- Current HyperRAM config: W956x8MKY, x8 DDR, 32-bit user data, burst 32, 96 MHz. Gowin IPUG944-2.1E lists ~42% efficiency for burst 32, giving a rough estimate of 80.64 MB/s. This is a guide-level estimate, not measured board throughput.
- Do not raise the 96 MHz memory clock solely to meet 30 fps. Verify actual write/read scheduling, FIFO margins, refresh/turnaround and simultaneous access first.
- Existing original top is one-shot; sustained 30 fps is not proven. The HDMI branch's frame reader is not yet integrated with live capture/write or frame ownership. See WORK_LOG/0016 and 0017.

## HyperRAM IP semantics verified from Gowin IPUG944-2.1E

- clk_out is the user-design clock at half of Memory Clk; current 96 MHz PHY clock implies nominal 48 MHz usr_clk.
- For continuous address operations, user address increment is burst length / 2. Burst Mode 32 therefore gives stride 16, matching the current reader assumption.
- Read command is cmd=0, write command is cmd=1.
- If HyperRAM PHY clock changes to 125.875 MHz, usr_clk becomes nominally 62.9375 MHz; all cycle-counted intervals/timeouts must be re-evaluated in time units.
- Exact legacy IP generator settings and actual hardware behavior still require local validation. See WORK_LOG/0017.


## Camera vs HDMI frame rate

- Current SVO wrapper uses 640x480V at 60Hz. The timing table totals 800x525 pixels; current 25.175 MHz clock yields about 59.94Hz.
- GC0308 VGA source target is 30fps at 24MHz XCLK.
- Working assumption: preserve 60Hz HDMI timing and repeat each camera frame twice. This requires two full-frame reads per source frame if replayed from HyperRAM.
- Updated ideal traffic: write 18.432 MB/s + read 36.864 MB/s = 55.296 MB/s, before overhead. The 96MHz/BL32 estimate of 80.64 MB/s leaves less margin and needs actual throughput validation.
- rgb565_fifo_stream currently stops after one frame; replay/repeat behavior and continuous memory scheduling are not implemented. See WORK_LOG/0018.


## 30fps / 60Hz memory service budget

- With 30 unique camera frames/s and 60Hz HDMI replay, ideal traffic is 18.432 MB/s write + 36.864 MB/s read = 55.296 MB/s aggregate.
- Current 21 usr_clk-cycle interval at 48MHz corresponds to 437.5ns; eight 32-bit words per interval is a simplified 73.14 MB/s service estimate before additional stalls.
- At 125.875MHz Memory Clk, usr_clk is nominally 62.9375MHz; 21 cycles would be 333.7ns, but preserve real-time spacing only by recalculating the interval from measured timing.
- 125.875MHz is below the W956x8MKY 200MHz maximum listed by IPUG944-2.1E; the generator's selectable frequency range is device/configuration-dependent and must be checked locally.
- A shared command scheduler and safe frame ownership policy are not yet implemented. See WORK_LOG/0019.


## HyperRAM frequency-range clarification

- IPUG944-2.1E gives W956x8MKY maximum operating frequency 200MHz. Its parameter table lists several selectable Memory Clock ranges (50–100/50–166/50–200MHz) depending on device/configuration; do not attribute 50–166MHz specifically to W956x8MKY without checking the table/generator mapping.
- 125.875MHz is below the documented 200MHz W956x8MKY maximum, but exact installed-generator support and timing closure still require local verification. See WORK_LOG/0020.

## Original capture/write path audit (2026-11-28)

- The original top is trigger-driven and one-shot. Capture FIFO #1 is drained by the HyperRAM writer as capture proceeds; the complete frame is not buffered on-chip before writing.
- The original sequencing starts readout only after the write-complete event. Its shared HyperRAM mux gives the writer priority during write command/data states; it does not implement sustained concurrent camera-write and HDMI-read scheduling.
- The HDMI frame reader and RGB565 stream adapter each consume one frame and stop in `ST_DONE`; neither repeats the same frame for the second 60 Hz HDMI refresh.
- A live 30 fps camera / approximately 60 Hz HDMI implementation therefore needs explicit frame ownership (preventing overwrite during display), repeated reads, and a single HyperRAM transaction scheduler. See WORK_LOG/0021.
- The RGB565 FIFO adapter's prefetch behavior has not yet been verified by a directed GHDL testbench.
