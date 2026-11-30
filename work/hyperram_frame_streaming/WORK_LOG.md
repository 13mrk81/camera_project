# HyperRAM Frame Streaming — Work Log

## Goal
Refactor the HyperRAM readout path from line-oriented transactions to continuous frame streaming, while preserving correct FIFO flow control and RGB565-to-RGB888 output behavior.

## Working rules
- Work incrementally; make one logical change at a time.
- Keep the original baseline files in this working directory before modifying them.
- Record design decisions, changes, test results, and unresolved questions here.
- Do not mark a change as tested unless compilation/simulation or hardware testing was actually performed.
- HyperRAM command/response behavior remains abstract until the Gowin IP timing and burst contract are verified.

## Baseline captured
Date: 2026-11-30

Files currently captured:
- `hdl/async_fifo_32.vhd` — dual-clock 32-bit asynchronous FIFO.
- `hdl/hyperram_line_reader.vhd` — current line-based HyperRAM reader.
- `hdl/hyperram_line_readout.vhd` — current line-based integration wrapper.
- `hdl/rgb565_line_serializer.vhd` — current line-based RGB565-to-RGB888 serializer.
- `hdl/test3_synthetic_frame_source.vhd` — deterministic synthetic byte/frame source.
- `hdl/Test3_24MHz_Synthetic_HyperRAM.vhd` — existing top-level integration baseline, including legacy camera/UART-related logic.

## Current behavior / known limitations
- Reader issues commands for one line and waits for a line acknowledgement before proceeding.
- Reader waits for the output FIFO to become empty before beginning the next line.
- FIFO writes are not backpressured by the HyperRAM response stream; a full FIFO is treated as fatal.
- The current top-level is a legacy integration and contains camera and UART paths. These are out of scope for the immediate synthetic streaming work.
- The legacy synthetic source and top-level are baselines only; they are not yet a working implementation of the requested 30 FPS source behavior.

## Agreed target behavior
- Trigger button starts periodic synthetic frame generation at 30 FPS.
- Frame timing and frame position continue even when a frame is dropped because the capture/write buffer is full.
- If the buffer becomes full during a frame, stop storing the remainder of that frame; do not resume storing midway through the same frame.
- At each frame boundary, start storing the next frame only when buffer capacity permits.
- Preserve exact valid-pixel extent for the stored frame. The reader/serializer must know how many pixels are valid, not merely how many words happened to be written.
- After the last valid pixel, serializer emits exactly enough black pixels to complete the output frame.
- Output FIFO capacity and flow control are independent of line length.
- HyperRAM read bursts and FIFO draining proceed continuously; the reader must not wait for a whole line to be consumed or for the output FIFO to become completely empty before issuing more reads.
- New read bursts are issued only when sufficient FIFO capacity is reserved for the entire burst, including responses from already accepted/in-flight bursts.
- Once a burst is accepted, drain all of its response beats; discard excess data if the valid-pixel boundary has already been reached.
- Serializer uses a pixel-level ready/valid interface and holds output data stable during downstream backpressure.
- HDMI-side consumption follows its pixel timing; output data must be available without imposing line-based fill/empty barriers.
- Source release occurs only after the final frame pixel has been accepted downstream.

## Change log
### 2026-11-30 — Initial workspace
- Created branch `work/hyperram-frame-streaming` from `main`.
- Added the baseline FIFO and line reader.
- No RTL behavior has been modified.
- No compile, simulation, synthesis, or hardware test has been run.

### 2026-11-30 — Serializer baseline added
- Added `hdl/rgb565_line_serializer.vhd` exactly as supplied.
- This is the current line-based baseline; no behavior changes were made.
- No compile, simulation, synthesis, or hardware test has been run.

### 2026-11-30 — Readout wrapper baseline added
- Added `hdl/hyperram_line_readout.vhd` exactly as supplied.
- No RTL modifications or tests have been performed.

### 2026-11-30 — Synthetic frame source added
- Added `hdl/test3_synthetic_frame_source.vhd` exactly as supplied.
- No RTL modifications or tests have been performed.

### 2026-11-30 — Legacy top-level baseline and scope clarified
- Added `hdl/Test3_24MHz_Synthetic_HyperRAM.vhd` exactly as supplied.
- Camera and UART integration are explicitly out of scope for the immediate work.
- Captured the requested behavior: trigger-started 30 FPS synthetic frames, frame-atomic drop on buffer-full, exact valid-pixel count, black fill to frame end, and continuous line-independent output FIFO operation.
- No compile, simulation, synthesis, or hardware test has been run.


### 2026-11-30 — Continuous readout RTL refactor
- Replaced the line-oriented FSM in `hdl/hyperram_line_reader.vhd` with a frame-word-count-driven reader.
- Reader reserves at least one full burst of FIFO capacity before asserting command valid. The command-valid signal is gated by the same reservation condition, so the adapter cannot accept a command prematurely.
- Reader drains every response beat of an accepted burst. Only the required frame words are written; padding beats in the final burst are discarded.
- Reader waits for the serializer's frame-complete acknowledgement before declaring the next frame buffer ready for reuse.
- Replaced the line-based serializer with a continuous pixel ready/valid stream. It emits exactly `valid_pixel_count_i` RGB565-derived pixels, then black pixels through the configured frame extent. Pixel data remains stable while stalled.
- Replaced the line-based wrapper with an asynchronous FIFO integration and bundled-data toggle CDC for the valid-pixel count and serializer completion event.
- The wrapper now exposes a pixel stream; it does not generate HDMI timing. A downstream timing generator must provide `pixel_ready_i` and consume the pixel stream.
- Integration contract: `frame_written_i` and `valid_pixel_count_i` are synchronous to `mem_clk`; the count must describe the frame stored at `G_BASE_ADDR`. A new frame must not be announced until `frame_ready_o` returns high.
- HyperRAM contract remains abstract: one accepted read command must return exactly `G_BURST_WORDS` beats, with the configured address stride. This must be verified against the actual Gowin adapter/IP.
- The legacy top-level `Test3_24MHz_Synthetic_HyperRAM.vhd` still instantiates the old UART/line-oriented wrapper interface and has not been integrated with the new pixel-stream interface. Do not treat the top-level as compile-ready after this interface change.
- No GHDL compile, simulation, synthesis, timing, CDC, or hardware test has been run. These changes are committed RTL edits, not verified behavior.


## SVO HDMI encoder VHDL translations
Date: 2026-11-30

Added VHDL translations of the reference SVO modules:
- `hdl/svo_enc.vhd` — timing/control-token generation, input pixel FIFO, frame-start alignment, blanking insertion, output FIFO prefill and AXI-stream backpressure.
- `hdl/svo_tmds.vhd` — TMDS transition-minimized symbol generation, running-disparity control, control-period symbols, and the original two-register output pipeline.

Reference Verilog sources:
- `references/sipeed_tangnano4k/hdmi_720p/src/hdmi/svo_enc.v`
- `references/sipeed_tangnano4k/hdmi_720p/src/hdmi/svo_tmds.v`
- Timing defaults were checked against `svo_defines.vh`.

Translation notes:
- `svo_enc` exposes explicit VHDL generics for active dimensions and porch/sync values instead of reproducing the Verilog string-valued `SVO_MODE` macro. Defaults match `SVO_MODE="640x480"`: 640x480 active, H front/sync/back = 24/56/80, V front/sync/back = 3/4/13, 24 bits/pixel.
- `SVO_FRAMERATE` is not a functional input to the original `svo_enc` module; the pixel clock and timing totals determine the output rate.
- Reset polarity, synchronous reset behavior, FIFO depths/pointer wrap, SOF alignment, blanking behavior, TMDS disparity decisions, control symbols, and output pipeline latency were preserved in the translation.
- Original Clifford Wolf copyright and permissive license notice are retained in both files.

Validation status:
- Source-level review completed against the reference Verilog and timing definitions.
- GHDL analysis/simulation, Gowin synthesis, timing analysis, and board validation have NOT yet been run. These files must not be treated as verified hardware-ready RTL until those checks pass.


### 2026-11-30 — Top-level HyperRAM-to-HDMI encoder integration
- Updated `Test3_24MHz_Synthetic_HyperRAM.vhd`; it remains the top-level entity.
- Replaced the stale line/UART readout mapping with the current continuous-frame `hyperram_line_readout` interface.
- The readout starts once the complete synthetic frame has been written to HyperRAM. The read adapter enable is sticky, while the frame descriptor is a one-cycle event.
- Routed RGB888 ready/valid pixels into `svo_enc`; the encoder's input-ready signal backpressures the RGB565 serializer.
- Generated the first-pixel SOF marker from the accepted-pixel count.
- Added three parallel `svo_tmds` instances for red, green, and blue. HSYNC/VSYNC control symbols are sent on blue; red and green use control symbol 0 during blanking.
- After the captured frame has been consumed, the top supplies continuous black active pixels to keep the raster timing and TMDS streams running.
- Added top-level ports for the pixel clock and three 10-bit parallel TMDS symbol lanes.
- With the current SVO porch values, the raster totals are 800x500; at 24 MHz this is 60 Hz. This is not the conventional VESA 640x480 timing of 800x525 at 25.175 MHz, so display compatibility must be checked.
- Legacy UART telemetry plumbing remains, but the RGB frame is routed to HDMI rather than UART.
- Validation: source integration only. GHDL analysis/simulation, Gowin synthesis, timing analysis, and board-level HDMI validation have NOT been run.
- Interface boundary: these ports expose 10-bit parallel TMDS symbols, not serialized differential HDMI pairs. A board-specific serializer (e.g. OSER10), 5x clock, differential output buffers, and pin constraints are still required for physical HDMI output.


### 2026-11-30 — Tang Nano 4K physical HDMI output and clocking
- Added `hdl/hdmi_tmds_output.vhd`: three `OSER10` serializers for Blue/Green/Red, one `OSER10` TMDS clock lane, and four `TLVDS_OBUF` differential output buffers.
- Replaced the previous parallel-TMDS top-level output ports with physical HDMI ports: `tmds_clk_p/n` and `tmds_d_p/n[2:0]`.
- Added the 5x clock path: `clk8 -> Gowin_PLLVR_1 (120 MHz) -> Gowin_CLKDIV (/5) -> clk24 (24 MHz)`. The existing second PLL remains `24 MHz -> 96 MHz` for HyperRAM.
- Added the Tang Nano 4K HDMI pin-constraint fragment and `HDMI_OUTPUT_SETUP.md`.
- Corrected the synthetic source instantiation to match the current `test3_synthetic_frame_source` interface, including `buffer_full_i`, `capture_enable_i`, and the unused sync/index outputs.
- Gowin IP configuration still required locally: regenerate/reconfigure `Gowin_PLLVR_1` for 8-to-120 MHz and add a `Gowin_CLKDIV` IP configured for divide-by-five. The generated IP source files are not included in this repository update.
- The physical output stage uses Gowin primitives and is not GHDL-simulatable without simulation models. The parallel 10-bit TMDS symbols remain available internally for RTL simulation.
- Current SVO raster remains custom 640x480 active, totals 800x500 at 24 MHz (60 Hz); it is not standard VESA 640x480 timing and monitor compatibility is not guaranteed.
- Validation: source review only. No GHDL analysis/simulation, Gowin synthesis, timing analysis, or board test has been run.

- Follow-up review: the synthetic source's capture-enable now uses the synchronized `write_done_sync_8` level rather than the raw HyperRAM-domain `write_done_reg`.
- Follow-up clock review: `Gowin_PLLVR_1` now exposes `pll120_locked`; the divide-by-five clock IP is held in reset until KEY2 is released and the 120 MHz PLL locks. This avoids a reset/clock startup deadlock. The generated PLL IP must therefore be regenerated with its lock output enabled.

- Added `sim/tb_svo_hdmi_pipeline.vhd` and `sim/README.md`. This simulation bypasses HyperRAM, PLL/CLKDIV IP, OSER10, and LVDS output primitives, and self-checks one full SVO raster plus all three parallel TMDS outputs.
- The standalone test expects 400,000 raster tokens, 307,200 active pixels, 28,000 HSYNC-active tokens, and 3,200 VSYNC-active tokens for the current 800×500 mode.
- GHDL is not installed in the current execution environment, so the new testbench has not been run here. The documented GHDL commands are ready for the user's local environment.
