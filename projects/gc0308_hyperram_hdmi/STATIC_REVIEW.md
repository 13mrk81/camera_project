# Static integration review — HyperRAM restoration

## Provenance and interface reconciliation

- Reference: `gowin_cameradrive/src/hyperram_memory_interface/` on `main`.
- Reference HyperRAM IPC: `DQ_WIDTH=8`, `PSRAM_WIDTH=8`, `MEMORY_CLK=96`, `BURST_MODE=32`, `ADDRWIDTH=22`, `INITIAL_LATENCY=6`, `CLOCKTYPE=DIFF`, `MEMORY_TYPE=W956x8MKY`.
- The restored project's generated `hyperram_memory_interface.vhd` has the same Git blob SHA as the reference generated VHDL. It is retained unchanged and enabled in the .gprj.
- The restored temporary VHDL template has the reference interface: physical DQ 8 bits, one CK/RWDS/CS/reset lane, user `wr_data`/`rd_data` 32 bits, and `data_mask` 4 bits.
- Top-level component declaration and port map use those same widths.

## Clock reconciliation

- Shared camera/HyperRAM PLL: `clk8=8 MHz` -> `clk96=96 MHz` on `CLKOUT`; `CLKOUTD` with `SDIV=4` supplies `clk24=24 MHz` for GC0308 XCLK/SCCB and the HyperRAM IP reference clock.
- HDMI PLL remains separate: `hdmi_ref_clk=27 MHz` -> `clk126=126 MHz`; CLKDIV /5 -> `clk_pixel=25.2 MHz`.
- The selected SVO 640x480V timing has totals 800x525, so 25.2 MHz gives exactly 60 Hz.
- HyperRAM `memory_clk` receives `clk96`; the HyperRAM user logic clock is the IP `clk_out` (nominally 48 MHz, pending confirmation in the generated-IP timing report).
- Reset assertion is qualified by the appropriate PLL lock; reset release is synchronized separately into clk24, cam_pclk, usr_clk, and clk_pixel domains.

## Burst and memory-map consistency checks

- The original camera design uses 8 x 32-bit words per burst, address increment 16, and 21 user-clock cycles between write bursts.
- The HDMI integration uses the same 8-word write/read burst geometry, 16 address-unit stride, and 21-cycle command interval.
- One 640x480 RGB565 frame = 614,400 bytes = 153,600 32-bit user words = 19,200 bursts.
- One frame occupies 307,200 16-bit address units; four slots occupy 1,228,800 units, within the 22-bit address space.
- `stream_start_armed` declaration initial value now matches its asynchronous reset value to address the reported DI0002 mismatch warning.

## Additional integration corrections

- Consolidated the 8 MHz -> 24 MHz camera PLL and 24 MHz -> 96 MHz HyperRAM PLL into one PLLVR: `CLKOUT=96 MHz`, `CLKOUTD=24 MHz` with `SDIV=4`. The HDMI PLL remains independent. This targets the Tang Nano 4K two-PLL device limit.
- Replaced the absolute path to the HyperRAM PLL wrapper with the repository-relative source path.
- Added a camera-PCLK-domain reset synchronizer for the packer and input FIFO write side; marked reset/CDC synchronizer stages with `async_reg` attributes.
- The frame-slot controller now replays the current display slot if no newer READY frame exists at a display boundary, preventing the reader from remaining idle while waiting for the next captured frame.
- Corrected the HDMI clock documentation: the checked-in PLL parameters produce 126 MHz from 27 MHz, then 25.2 MHz after CLKDIV /5 (not 125.875/25.175 MHz).
- Added generated-clock SDC constraints for clk96, clk24, clk126, and clk_pixel. The HyperRAM IP user clock and external camera PCLK still require confirmation/constraining from the final timing report and sensor timing.

## Static-review limitations and open blockers

This is a source-level reconciliation only. No Gowin synthesis, place-and-route, timing analysis, or board test was run from this environment. The new CLKOUTD PLL configuration and frame-replay correction therefore remain to be confirmed in Gowin and on hardware. No testbench was added, consistent with the agreed direct-board validation approach.

The TMDS transmitter now uses `TLVDS_OBUF` for Tang Nano 4K and routes both `O` and `OB` to top-level positive/negative ports. The `.cst` retains Sipeed's Tang Nano 4K differential-pair `IO_LOC` notation on each positive port. PA2014 clearance still requires Gowin synthesis and place-and-route confirmation.

The principal reset-release crossings now use domain-specific synchronizers, including the external camera PCLK domain. CDC closure is not claimed: the remaining crossings and reset paths still require review against Gowin CDC/timing reports, particularly the HyperRAM IP `usr_clk` boundary and the asynchronous camera input interface.

The throughput calculation is nominal only: at 48 MHz user clock, 32 bytes per burst, and a 21-cycle command interval, the theoretical aggregate service rate is about 73.1 MB/s. A 2:1 read/write allocation gives about 48.8 MB/s read and 24.4 MB/s write, above the nominal 36.864 MB/s HDMI replay and 18.432 MB/s 30 fps camera write rates. Actual efficiency, refresh, PHY stalls, and timing margin still require measurement on the generated IP and board.
