# GC0308 + Original HyperRAM + HDMI

This project integrates the existing GC0308 RGB565 capture path with HyperRAM frame storage and Sipeed SVO/TMDS output. It does **not** use the Sipeed camera/OV2640/VDMA architecture.

## Data path

`GC0308 -> camera_interface -> rgb565_live_frame_packer -> input async FIFO -> hyperram_frame_writer -> hyperram_burst_arbiter -> HyperRAM -> hyperram_burst_arbiter -> hyperram_frame_reader -> output async FIFO -> rgb565_fifo_stream -> SVO -> TMDS`.

Exactly two streaming FIFOs are used:
1. Camera to HyperRAM writer.
2. HyperRAM reader to HDMI pixel stream.

Four complete frames are stored in HyperRAM to decouple 30 fps capture, memory write completion and 60 Hz HDMI replay. If no newer frame is READY at a display-frame boundary, the current display slot is replayed. This is not an additional on-chip streaming FIFO.

## Memory map

BL32, 8 x 32-bit user words per burst, +16 user-address units per burst. One frame is 153,600 32-bit words = 19,200 bursts = 307,200 user-address units = 614,400 bytes.

| Slot | Base address (user units) |
|---|---:|
| 0 | 0 |
| 1 | 307,200 |
| 2 | 614,400 |
| 3 | 921,600 |

End-exclusive address: 1,228,800 units. Total storage: 2,457,600 bytes, within nominal 8 MB W956x8MKY capacity.

## Clocks

- Shared camera/HyperRAM PLL: 8 MHz -> 96 MHz (`CLKOUT`) and 24 MHz (`CLKOUTD`, `SDIV=4`). The 24 MHz output drives GC0308 XCLK/SCCB and the HyperRAM IP reference clock; 96 MHz drives HyperRAM `memory_clk`.
- HDMI PLL: 27 MHz -> 126 MHz serializer clock (`CLKOUT`).
- HDMI CLKDIV /5: 25.2 MHz pixel clock; the selected 640x480V timing totals 800x525, yielding 60 Hz.
- HyperRAM IP `clk_out` supplies the user logic clock (nominally 48 MHz).

The HyperRAM IP settings and generated VHDL are restored from the original working project. See `IP_REGENERATION_REQUIRED.md` for the exact provenance and validation boundary.

## Build and validation

Open `gc0308_hyperram_hdmi.gprj` in Gowin IDE V1.9.11.03, run synthesis and place-and-route, and inspect the clock, I/O, and timing reports before programming the board.

No testbench is included by design; board testing is the agreed validation route. The design has not yet been recompiled or validated on hardware after this integration change.
