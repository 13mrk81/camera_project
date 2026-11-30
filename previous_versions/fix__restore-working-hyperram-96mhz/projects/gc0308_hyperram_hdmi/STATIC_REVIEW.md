# Static integration review — HyperRAM restoration

## Provenance and interface reconciliation

- Reference: `gowin_cameradrive/src/hyperram_memory_interface/` on `main`.
- Reference HyperRAM IPC: `DQ_WIDTH=8`, `PSRAM_WIDTH=8`, `MEMORY_CLK=96`, `BURST_MODE=32`, `ADDRWIDTH=22`, `INITIAL_LATENCY=6`, `CLOCKTYPE=DIFF`, `MEMORY_TYPE=W956x8MKY`.
- The restored project's generated `hyperram_memory_interface.vhd` has the same Git blob SHA as the reference generated VHDL. It is retained unchanged and enabled in the .gprj.
- The restored temporary VHDL template has the reference interface: physical DQ 8 bits, one CK/RWDS/CS/reset lane, user `wr_data`/`rd_data` 32 bits, and `data_mask` 4 bits.
- Top-level component declaration and port map use those same widths.

## Clock reconciliation

- `clk8 -> clk24`: retained camera/SCCB clock.
- New uniquely named `Gowin_PLLVR_HYPERRAM`: cloned from the original project's generated 24 MHz -> 96 MHz PLL wrapper, with its own 96 MHz IPC record.
- HDMI PLL remains separate: 27 MHz -> 125.875 MHz; CLKDIV /5 -> 25.175 MHz.
- HyperRAM `memory_clk` now receives `clk96`; the HyperRAM user logic clock is the IP `clk_out`.
- HyperRAM reset and user-clock-domain reset are now qualified by the HyperRAM PLL lock, independently of HDMI PLL lock.

## Burst and memory-map consistency checks

- The original camera design uses 8 x 32-bit words per burst, address increment 16, and 21 user-clock cycles between write bursts.
- The HDMI integration uses the same 8-word write/read burst geometry, 16 address-unit stride, and 21-cycle command interval.
- One 640x480 RGB565 frame = 614,400 bytes = 153,600 32-bit user words = 19,200 bursts.
- One frame occupies 307,200 16-bit address units; four slots occupy 1,228,800 units, within the 22-bit address space.
- `stream_start_armed` declaration initial value now matches its asynchronous reset value to address the reported DI0002 mismatch warning.

## Static-review limitations and open blockers

This is a source-level reconciliation only. No Gowin synthesis, place-and-route, timing analysis, or board test was run from this environment. No testbench was added, consistent with the agreed direct-board validation approach.

The previously reported PA2014 errors are **not fixed by the HyperRAM restoration**: `svo_stream_tx.v` still connects each `ELVDS_OBUF.OB` output to an internal `*_unused` wire rather than an entity output port. The four TMDS negative outputs / differential pin mapping need a separate, board-constraint-aware correction before P&R can be considered clean.

A further CDC item remains for review: top-level `rst_n` is released synchronously to `clk8` but is also used as an asynchronous reset in camera-pixel-clock logic. Reset deassertion should be synchronized independently to `cam_pclk` before treating CDC/reset closure as complete.

The throughput calculation is nominal only: at 48 MHz user clock, 32 bytes per burst, and a 21-cycle command interval, the theoretical aggregate service rate is about 73.1 MB/s. A 2:1 read/write allocation gives about 48.8 MB/s read and 24.4 MB/s write, above the nominal 36.864 MB/s HDMI replay and 18.432 MB/s 30 fps camera write rates. Actual efficiency, refresh, PHY stalls, and timing margin still require measurement on the generated IP and board.
