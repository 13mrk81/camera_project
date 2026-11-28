# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0023-hyperram-address-map.md

## User-confirmed implementation decisions

- Base the HDMI design on the existing `main/gowin_cameradrive` GC0308 + HyperRAM project, not Sipeed's camera/VDMA integration.
- Do not create testbenches; the user will validate directly on Tang Nano 4K.
- Keep two streaming FIFOs:
  - Input FIFO #1: camera/RGB565 packer -> HyperRAM writer.
  - Output FIFO #2: HyperRAM reader -> HDMI pixel stream.
- These are not complete frame buffers. Use two full-frame slots in HyperRAM for 30 unique camera fps / approximately 60 Hz HDMI replay.
- A single HyperRAM transaction scheduler must arbitrate read/write operations.

## Verified original writer behavior and HyperRAM address map

Original writer source: `main/gowin_cameradrive/src/Camera_HyperRAM_OneFrame.vhd`.

- Input capture FIFO is drained in eight-word groups.
- Writer starts at address zero and advances by 16 after each completed burst.
- Generated IP config: `ADDRWIDTH=22`, `BURST_MODE=32`, `DQ_WIDTH=8`, `PSRAM_WIDTH=8`, `W956x8MKY`, `MEMORY_CLK=96`.
- Gowin IPUG944-2.1E section 4.4.2 defines the address as a 16-bit word address (2 bytes per address unit for one chip), with continuous burst progression of burst length / 2. For Burst Mode 32, the increment is 16.
- The generated IP exposes 32-bit user data, so each burst transports eight 32-bit words = 32 bytes = 16 user-address units.
- Verified two-slot map in 22-bit user-address units:
  - Slot A: base 0, end-exclusive 307,200.
  - Slot B: base 307,200, end-exclusive 614,400.
  - Last burst command addresses: 307,184 and 614,384.
- Two slots consume 1,228,800 bytes, within nominal 8 MB W956x8MKY capacity.
- Do not treat these bases as byte offsets. See `WORK_LOG/0023-hyperram-address-map.md`.

## Command spacing

Gowin IPUG944-2.1E Table 4-2 specifies minimum Tcmd=19 user clocks for Burst Mode 32 at HyperRAM speeds <=166 MHz; 24 clocks above 166 MHz. Current 96 MHz configuration is <=166 MHz. Existing 21-cycle spacing exceeds the 19-cycle minimum, but scheduler turnaround/data timing still needs implementation and validation.

## Frame and stream requirements

- 640x480 RGB565 = 614,400 bytes = 153,600 x 32-bit user words.
- 30 unique camera frames/s.
- HDMI timing remains approximately 60 Hz; repeat each completed camera frame twice.
- Input/output streaming FIFOs remain separate from the two HyperRAM frame slots.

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

Two PLLs are available and currently used by camera/control and HyperRAM. HDMI clock plan and any HyperRAM IP regeneration remain unresolved.

## Current branch RTL

- SVO encoder and TMDS output wrapper.
- RGB565 FIFO stream adapter.
- Continuous HyperRAM frame reader.
- 32-bit asynchronous FIFO.
- Original camera capture and writer have not yet been extracted into an integrated UART-free HDMI top.
- No shared continuous read/write scheduler or frame ownership controller exists yet.

## Blocking items

1. Implement shared HyperRAM scheduler with burst ownership and read response tracking.
2. Implement frame-slot ownership and safe frame-boundary swap using the verified bases.
3. Integrate original camera/config/packer/writer with HDMI reader and SVO/TMDS.
4. Resolve PLL allocation and HyperRAM IP clock configuration.
5. Add Gowin project manifest and final constraints.

## Validation status

No testbench is planned, per user instruction. No simulation, Gowin compile, synthesis, P&R, timing/CDC closure or physical board test has been performed. **This branch is not build-ready.**

See `WORK_LOG/0022-two-stream-fifos-and-frame-ownership.md` and `WORK_LOG/0023-hyperram-address-map.md`.
