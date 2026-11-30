# 0022 — Two streaming FIFOs and HyperRAM frame ownership

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## User decisions

- Do not create testbenches for this integration. The user will validate directly on the Tang Nano 4K board.
- Keep exactly the two streaming FIFO roles in the data path:
  1. Input FIFO #1: camera/RGB565 packer to HyperRAM writer.
  2. Output FIFO #2: HyperRAM read path to HDMI pixel stream.
- Do not replace the existing camera + HyperRAM baseline with Sipeed's OV2640/VDMA camera-HDMI design.

## What the original top-level confirms

Inspection of `main/gowin_cameradrive/src/Camera_HyperRAM_OneFrame.vhd` confirms:

- Capture FIFO #1 is filled from the camera/packer path and drained in eight-word groups by the HyperRAM writer.
- The writer uses an address register initialized to zero and advances it by 16 after each completed eight-word burst.
- The original top multiplexes the single HyperRAM user interface. During writer command/data states, the writer owns the interface; otherwise the read adapter owns it.
- The original writer reaches a one-shot done state. The UART-era reader starts after the write-complete event. This is not a live read/write scheduler.
- The original source itself comments that address units and command/data timing belong to the generated Gowin IP and require confirmation against the generated example/documentation.

## Frame storage is not the same thing as a streaming FIFO

For 640x480 RGB565:

- One frame = 640 x 480 x 2 = 614,400 bytes.
- One frame = 153,600 32-bit words.
- Two HyperRAM frame slots require 1,228,800 bytes (1.2288 MB), within the nominal 8 MB capacity of the W956x8MKY device.

The two on-chip streaming FIFOs absorb rate/clock-domain differences; they do not preserve a complete image. For live camera capture at 30 unique frames/s while HDMI refreshes at about 60 Hz, two HyperRAM frame slots are needed to avoid overwriting the frame currently being displayed. HDMI must replay the completed frame for the second refresh.

## Address-map caution — implementation blocker

The original writer's burst-address progression is known from RTL: 8 x 32-bit words per burst, address increment 16. The HDMI reader also currently assumes stride 16.

However, the exact address unit/byte mapping of the generated Gowin HyperRAM IP has not yet been established from the generated IP documentation/example. Therefore, do not hard-code a second frame base as a guessed value (for example, do not assume the second slot starts at 153,600 or 307,200 address units). First verify how the 22-bit user address maps to the HyperRAM device address and confirm whether the generated IP applies any internal address shift.

Once verified, define:
- slot A base,
- slot B base,
- words per frame,
- bursts per frame,
- address increment per burst,
- final address bound for each slot.

## Shared HyperRAM interface requirement

There is one generated HyperRAM user interface. Read and write engines must not independently drive it. The eventual design needs one shared command scheduler/arbitration point with explicit ownership and transaction completion tracking. A simple combinational writer-priority mux is insufficient for continuous operation unless it is extended to account for complete in-flight bursts, read response beats, turnaround and refresh constraints.

The two streaming FIFOs remain as requested; the shared scheduler is a separate control function, not a third data FIFO.

## Validation approach

No testbench will be added, per user instruction. The implementation will be prepared for direct board testing. This does not waive the need to inspect synthesis/P&R reports, clock constraints, CDC paths and on-board behavior. Until those are performed, the design must not be described as build-ready or validated.

## Next implementation sequence

1. Verify HyperRAM user-address mapping from the exact generated IP and its matching Gowin reference example.
2. Extract the original capture/packer/write logic into a UART-free HDMI top without changing its camera configuration or write protocol.
3. Add explicit frame-slot base selection and frame ownership.
4. Replace the one-shot writer/read mux with a shared transaction scheduler that preserves burst integrity and tracks read response beats.
5. Connect the existing output FIFO to the RGB565 stream adapter and SVO/TMDS path.
6. Resolve the two-PLL clock plan and regenerate the HyperRAM IP if the selected memory clock changes.
7. Deliver the Gowin project manifest and constraints, then hand over for board validation.

