# GC0308 + Original HyperRAM + HDMI

## Integration baseline

This HDMI implementation is based on the existing `gowin_cameradrive` project in the `main` branch, **not** on Sipeed's camera/OV2640 + Video Frame Buffer integration.

Intended data path:

`GC0308 DVP (RGB565) -> original camera capture/packer -> input FIFO #1 -> HyperRAM writer -> HyperRAM frame storage -> shared HyperRAM scheduler/read path -> output FIFO #2 -> RGB565-to-RGB888 stream adapter -> SVO encoder -> TMDS`.

Sipeed's `hdmi_720p` is used only for SVO video encoding and TMDS output reference.

## Buffering contract

- **Input FIFO #1:** camera/RGB565 packer to HyperRAM writer.
- **Output FIFO #2:** HyperRAM reader to HDMI pixel stream.
- Two full-frame slots in HyperRAM preserve the displayed frame while the next camera frame is written.

## Verified HyperRAM frame map

The generated IP is configured for a 22-bit user address, BL32, x8 W956x8MKY and 32-bit user data. Gowin IPUG944-2.1E section 4.4.2 defines one address unit as a 16-bit word (2 bytes for one chip) and BL32 address progression as 16 units.

| Region | Base (user-address units) | End-exclusive |
|---|---:|---:|
| Frame slot A | 0 | 307,200 |
| Frame slot B | 307,200 | 614,400 |

Each frame is 153,600 32-bit words = 19,200 bursts = 307,200 user-address units = 614,400 bytes. The two slots occupy 1,228,800 bytes within the nominal 8 MB device capacity. These base values are not byte offsets.

## Shared HyperRAM scheduler

`hyperram_burst_arbiter.vhd` has been added as a staged single-owner scheduler. It serializes complete read/write bursts, forwards read response beats, applies a 21-cycle command cooldown and provides 2:1 read preference when both sides are pending. It is not yet connected to the writer, frame reader or generated IP.

## Clock and pin decisions

- `clk8`: 8 MHz board input, moved to pin 10.
- `cam_clk`: original 24 MHz camera clock.
- Existing HyperRAM IP: 96 MHz memory clock.
- `hdmi_ref_clk`: 27 MHz input on pin 45.
- HDMI TMDS pairs: 28/27, 30/29, 32/31, 35/34.
- Two PLLs are available; HDMI clock allocation and any HyperRAM IP regeneration remain unresolved.

## Current status

No integrated UART-free top-level or Gowin project manifest exists yet. The arbiter is staged but not integrated. Writer/reader handshake refactoring, frame ownership, final clocking, constraints and board validation remain.

No testbench will be added per user instruction. No simulation, Gowin compile, synthesis, P&R, timing closure or board validation is claimed.
