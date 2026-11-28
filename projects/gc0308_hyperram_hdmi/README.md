# GC0308 + Original HyperRAM + HDMI

This project integrates the existing GC0308 RGB565 capture path with HyperRAM frame storage and Sipeed SVO/TMDS output. It does **not** use the Sipeed camera/OV2640/VDMA architecture.

## Data path

`GC0308 -> camera_interface -> rgb565_live_frame_packer -> input async FIFO -> hyperram_frame_writer -> hyperram_burst_arbiter -> HyperRAM -> hyperram_burst_arbiter -> hyperram_frame_reader -> output async FIFO -> rgb565_fifo_stream -> SVO -> TMDS`.

Exactly two streaming FIFOs are used:
1. Camera to HyperRAM writer.
2. HyperRAM reader to HDMI pixel stream.

Four complete frames are stored in HyperRAM to decouple 30 fps capture, memory write completion and 60 Hz HDMI replay. This is not an additional on-chip streaming FIFO.

## Memory map

BL32, 8 x 32-bit words per burst, +16 user-address units per burst. One frame is 153,600 32-bit words = 19,200 bursts = 307,200 user-address units = 614,400 bytes.

| Slot | Base address (user units) |
|---|---:|
| 0 | 0 |
| 1 | 307,200 |
| 2 | 614,400 |
| 3 | 921,600 |

End-exclusive address: 1,228,800 units. Total storage: 2,457,600 bytes, within nominal 8 MB W956x8MKY capacity.

## Clocks

- PLL #1: 8 MHz -> 24 MHz camera/SCCB.
- PLL #2: 27 MHz -> 125.875 MHz HDMI 5x / HyperRAM PHY.
- CLKDIV /5: 25.175 MHz pixel clock.
- HyperRAM IP .ipc uses 126 MHz as the nearest integer configuration value.

**Regenerate the HyperRAM IP before compiling.** The checked-in generated RTL is still the original 96 MHz configuration and must not be used with the 125.875 MHz clock. See `IP_REGENERATION_REQUIRED.md`.

## Build

Open `gc0308_hyperram_hdmi.gprj` in Gowin IDE V1.9.11.03. Regenerate HyperRAM IP as described above, ensure the regenerated VHDL output is in the project, then compile and inspect P&R/timing reports.

No testbench is included by design; board testing is the agreed validation route. The RTL has not yet been compiled or validated in Gowin.
