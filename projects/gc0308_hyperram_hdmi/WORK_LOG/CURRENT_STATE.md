# Current State — Resume Here

Last updated: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi
Last work-log entry: 0024-shared-hyperram-burst-scheduler.md

## User-confirmed implementation decisions

- Base the HDMI design on the existing `main/gowin_cameradrive` GC0308 + HyperRAM project, not Sipeed's camera/VDMA integration.
- Do not create testbenches; the user will validate directly on Tang Nano 4K.
- Keep two streaming FIFOs:
  - Input FIFO #1: camera/RGB565 packer -> HyperRAM writer.
  - Output FIFO #2: HyperRAM reader -> HDMI pixel stream.
- Use two full-frame slots in HyperRAM for 30 unique camera fps / approximately 60 Hz HDMI replay.
- One shared HyperRAM scheduler owns the generated IP user interface.

## Verified HyperRAM frame map

Generated IP: 22-bit user address, Burst Mode 32, x8 W956x8MKY, 32-bit user data, 96 MHz PHY.
Gowin IPUG944-2.1E section 4.4.2: one address unit is a 16-bit word (2 bytes for one chip), and burst progression is burst length / 2 = 16 units for BL32.

| Region | Base (user-address units) | End-exclusive |
|---|---:|---:|
| Frame slot A | 0 | 307,200 |
| Frame slot B | 307,200 | 614,400 |

Each frame: 153,600 x 32-bit words, 19,200 bursts, 307,200 address units, 614,400 bytes. See `WORK_LOG/0023-hyperram-address-map.md`.

## Shared scheduler staged

Added `src/hyperram_burst_arbiter.vhd`:
- Complete-burst write request interface.
- Read request interface and 8-beat response forwarding.
- Single owner; no write command while read response beats are outstanding.
- Configurable command cooldown (default 21 user clocks).
- Weighted 2:1 read preference when both sides request continuously.
- Sticky error for read-valid outside an outstanding read.

This block is **not integrated yet**. Writer and frame reader still need handshake refactoring, then it must be connected to the generated HyperRAM IP.

## Existing RTL

- SVO encoder and TMDS output wrapper.
- RGB565 FIFO stream adapter.
- Continuous HyperRAM frame reader.
- 32-bit asynchronous FIFO.
- Original camera capture and writer have not yet been extracted into an integrated UART-free HDMI top.

## Blocking items

1. Refactor writer to submit complete bursts through arbiter.
2. Refactor frame reader to request bursts through arbiter and consume returned data.
3. Connect arbiter to the one generated HyperRAM IP instance.
4. Implement frame-slot ownership and safe frame-boundary swap.
5. Integrate camera/config/packer/writer with HDMI reader and SVO/TMDS.
6. Resolve PLL allocation and HyperRAM IP clock configuration.
7. Add Gowin project manifest and final constraints.

## Validation status

No testbench is planned, per user instruction. No simulation, Gowin compile, synthesis, P&R, timing/CDC closure or physical board test has been performed. **This branch is not build-ready.**

See work logs 0022–0024.
