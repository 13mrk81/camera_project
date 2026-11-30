# 0010 — SVO control FIFO pointer correction

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Finding

The imported SVO encoder used 2-bit read/write pointers for a 4-entry control FIFO. The upstream Sipeed issue #10 documents a synthesis/behavior regression associated with this pointer logic and discusses extending the pointers. The proposed patch variants in that issue are not fully consistent, so this project uses an explicit 4-entry ring-buffer implementation rather than copying one of the ambiguous variants.

## Change

- Widened control FIFO read/write pointers to 3 bits (two address bits plus one wrap bit).
- Added a proper full condition: wrap bits differ while the low two address bits match.
- Kept the FIFO storage depth at four entries and indexed storage only with pointer bits [1:0].
- Widened the occupancy subtraction to 3 bits, allowing values 0 through 4.

This preserves the four-entry storage while making full/empty distinction explicit. The pixel FIFO and output FIFO were not changed.

## Verification status

- Static source transformation checked for all control FIFO memory index references.
- No simulation, Gowin synthesis, P&R or hardware test has yet been run.
- A directed testbench should verify wraparound, full/empty transitions, frame-start alignment and sustained encoder operation before relying on this block.
