# 0021 — Original capture/write path audit and live-frame requirements

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## Scope

Inspected the current `main/gowin_cameradrive/src/Camera_HyperRAM_OneFrame.vhd` baseline against the HDMI branch RTL. No RTL or clock configuration was changed in this entry.

The required source baseline remains the user's GC0308 + RGB565 + HyperRAM implementation. Sipeed's camera/VDMA design remains excluded; only its SVO/TMDS video-output blocks are used.

## Confirmed behavior in the original top

1. The original top has a KEY1-triggered, one-shot camera transfer protocol. The trigger is debounced in the 8 MHz domain and crosses to the 24 MHz camera-control domain.
2. GC0308 data is packed into 32-bit words containing two RGB565 pixels. Capture FIFO #1 is read by the HyperRAM writer in eight-word groups.
3. The writer starts when at least one eight-word burst is available in Capture FIFO #1. It therefore writes while camera capture is still filling that FIFO; it is not a design that buffers a complete 640x480 frame in the FPGA first.
4. The writer emits one command word and seven subsequent data beats for each eight-word burst. It then waits for the configured inter-burst interval. With the current defaults, `G_WRITE_BURST_INTERVAL_CYCLES=21` and `usr_clk=48 MHz`.
5. The readout path is started only after the write-complete event is reported to the UART protocol. The shared HyperRAM command/data mux gives the writer priority during `W_WRITE_CMD` and `W_WRITE_DATA`; otherwise it passes the read adapter signals.
6. Consequently, the existing one-shot sequencing avoids concurrent read/write ownership by serializing the phases: capture/write first, then readout. That sequencing cannot by itself support uninterrupted camera capture plus HDMI display.

## Live 30 fps camera / approximately 60 Hz HDMI implications

- A new unique camera frame arrives every 33.333 ms.
- The HDMI timing remains approximately 59.94 Hz, so each source frame is displayed twice.
- One frame is 614,400 bytes. The sustained memory traffic target is approximately 18.432 MB/s writes plus 36.864 MB/s reads, or 55.296 MB/s total payload before protocol overhead.
- The current HDMI frame reader is one-shot: it starts from one `frame_written_i` event, reads exactly one frame, then remains in `ST_DONE`. It does not autonomously replay the frame for the second HDMI refresh.
- The current RGB565 stream adapter also terminates in `ST_DONE` after one frame. It has no frame-repeat or frame-ownership interface.
- A live implementation therefore needs explicit frame ownership so the camera cannot overwrite a frame while HDMI is reading it. A two-frame buffer allocation is a likely minimum for capture/display overlap, but address partitioning and safe swap timing must be checked against the actual HyperRAM address semantics and frame cadence before RTL is committed.
- The shared HyperRAM interface needs one scheduler/arbiter. The writer and reader must not independently drive `addr/cmd/cmd_en/wr_data`. The scheduler must account for burst completion, write/read turnaround, refresh, and the actual IP response timing.

## Current RTL audit notes

### `rgb565_fifo_stream.vhd`

- The two-pixel word order and RGB565-to-RGB888 expansion match the original packer convention: `[31:16]` is the first/left pixel and `[15:0]` the second/right pixel.
- The prefetch path is intended to request the next 32-bit word while the first pixel is accepted, then hold the second pixel until that word is available. This is a plausible way to sustain one word per two accepted pixel clocks after initial fill.
- This behavior has not yet been covered by a directed GHDL testbench. Required cases: first-word latency, next-word prefetch, FIFO-empty stall/retry, pixel backpressure, exact final-pixel termination, SOF pulse, and frame restart.
- The module currently supports one frame per start event, not automatic two-refresh replay.

### `hyperram_frame_reader.vhd`

- The reader expects exactly eight valid 32-bit beats per accepted command and advances the address by 16.
- It reserves FIFO space for one complete burst plus a configurable safety margin.
- Its one-shot `ST_DONE` behavior is intentional for the current module but must be changed or wrapped for repeated frame reads.
- The assumed response beat count, address stride, and command spacing still need validation against the generated IP and a simulation model.

### HyperRAM IP / clocks

- The original top connects the generated IP's `clk` to 24 MHz and `memory_clk` to 96 MHz; `clk_out` is the user clock used by the writer/reader.
- The branch contains the generated, protected Gowin HyperRAM IP artifacts and the current `.ipc` configuration is still `MEMORY_CLK=96`.
- The protected generated source cannot be used as a substitute for validating the controller's internal timing. Do not drive it at 125.875 MHz until the IP is regenerated for that frequency and the timing/PHY constraints are checked.
- The branch currently has PLL wrappers for the original 8→24 MHz and 24→96 MHz clock plan. The HDMI reference clock/PLL path is not yet implemented in a project top.

## Consequence for the next implementation step

Do not connect the existing frame reader directly to the original top's HyperRAM signals. First establish the shared memory transaction contract and frame-buffer ownership rules, then integrate the writer and reader through a single command scheduler. In parallel, add a GHDL testbench for `rgb565_fifo_stream` and a transaction-level testbench for the frame reader/arbiter.

## Validation status

- Source inspection: completed for the original top, branch frame reader, FIFO, RGB565 stream adapter, clock wrappers, and SVO stream wrapper.
- Simulation: not run.
- Gowin synthesis / P&R / timing: not run.
- Board validation: not run.
- This branch remains not build-ready.
