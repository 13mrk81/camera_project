# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0022-two-stream-fifos-and-frame-ownership.md

## User-confirmed implementation decisions

- The HDMI project must remain based on the existing GC0308 + HyperRAM project in `main/gowin_cameradrive`, not Sipeed's camera/VDMA integration.
- Do not create testbenches; the user will validate directly on the Tang Nano 4K.
- Keep two streaming FIFOs:
  - Input FIFO #1: camera/RGB565 packer -> HyperRAM writer.
  - Output FIFO #2: HyperRAM reader -> HDMI pixel stream.
- These FIFOs are not full-frame storage. Use two frame slots in HyperRAM for 30 unique camera fps / approximately 60 Hz HDMI replay.
- One shared HyperRAM transaction scheduler must arbitrate reads and writes; the current writer-priority mux is only suitable for the original one-shot sequencing.

## Confirmed original writer behavior

Source: `main/gowin_cameradrive/src/Camera_HyperRAM_OneFrame.vhd`.

- Input capture FIFO is drained in eight-word bursts.
- Writer address initializes to zero and advances by 16 after each completed eight-word burst.
- Writer owns the HyperRAM interface during write command/data states; the read adapter owns it otherwise.
- Original writer and readout are one-shot, sequenced write-complete then readout.
- Generated IP address-unit mapping is not yet established. Do not guess the second frame-slot base from pixel/word counts alone.

## Frame storage arithmetic

- 640x480 RGB565 = 614,400 bytes = 153,600 x 32-bit words.
- Two frame slots = 1,228,800 bytes, nominally within the 8 MB W956x8MKY capacity.
- HDMI 60 Hz repeats each 30 fps camera frame twice.
- Slot base address units remain TBD pending verification of the generated Gowin IP address mapping.

## Clock and pin decisions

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

The board has two PLLs. Existing camera/control and HyperRAM paths use both. HDMI timing requires an additional clock domain; the candidate clock plan still requires local PLL/IP verification. Do not feed a different clock into the current 96 MHz HyperRAM IP without regenerating and validating it.

## Current branch RTL

- SVO encoder and TMDS output wrapper.
- RGB565 FIFO stream adapter.
- Continuous HyperRAM frame reader.
- 32-bit asynchronous FIFO.
- Original camera capture and writer have not yet been extracted into an integrated UART-free HDMI top.
- No shared continuous read/write scheduler or frame-slot ownership controller exists yet.

## Blocking items

1. Verify generated HyperRAM IP address-unit mapping and command/data timing.
2. Define frame-slot A/B base addresses in verified user-address units.
3. Implement shared scheduler and safe frame ownership.
4. Integrate original camera/config/packer/writer with HDMI reader and SVO/TMDS.
5. Resolve PLL allocation and HyperRAM IP clock configuration.
6. Add Gowin project manifest and final constraints.

## Validation status

No testbench is planned, per user instruction. No simulation, Gowin compile, synthesis, P&R, timing/CDC closure or physical board test has been performed. **This branch is not build-ready.**

See `WORK_LOG/0022-two-stream-fifos-and-frame-ownership.md`.
