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

The following two files were also supplied earlier in the conversation, but their complete source text is not currently available in the branch-creation context. They must be added from the exact supplied versions before the baseline set is considered complete:
- `hyperram_line_readout.vhd`
- `rgb565_line_serializer.vhd`

## Current behavior / known limitations
- Reader issues commands for one line and waits for a line acknowledgement before proceeding.
- Reader waits for the output FIFO to become empty before beginning the next line.
- FIFO writes are not backpressured by the HyperRAM response stream; a full FIFO is treated as fatal.
- This is incompatible with continuous frame streaming and must be redesigned together with the wrapper and serializer.

## Agreed target behavior
- Reader may issue a new Burst only when FIFO capacity is sufficient for the full Burst, after accounting for accepted but not-yet-returned Burst beats.
- Once a Burst is accepted, all of its response beats must be drained, even if some trailing words are no longer needed; excess words are discarded.
- Serializer uses a pixel-level ready/valid interface and holds output data stable during downstream backpressure.
- After the valid-pixel boundary, serializer emits black pixels through the end of the frame.
- Source release occurs only after the final frame pixel has been accepted downstream.

## Change log
### 2026-11-30 — Initial workspace
- Created branch `work/hyperram-frame-streaming` from `main`.
- Added the two complete source files available in the current conversation context.
- No RTL behavior has been modified.
- No compile, simulation, synthesis, or hardware test has been run.


### 2026-11-30 — Serializer baseline added
- Added `hdl/rgb565_line_serializer.vhd` exactly as supplied.
- This is the current line-based baseline; no behavior changes were made.
- No compile, simulation, synthesis, or hardware test has been run.


### 2026-11-30 — Readout wrapper baseline added
- Added `hdl/hyperram_line_readout.vhd` exactly as supplied.
- The baseline set now includes the FIFO, line reader, serializer, and readout wrapper.
- No RTL modifications, compile, simulation, synthesis, or hardware tests have been performed.


### 2026-11-30 — Synthetic frame source added
- Added `hdl/test3_synthetic_frame_source.vhd` exactly as supplied.
- This module is included as a synthetic stimulus/source baseline for the streaming tests.
- No RTL modifications, compile, simulation, synthesis, or hardware tests have been performed.
