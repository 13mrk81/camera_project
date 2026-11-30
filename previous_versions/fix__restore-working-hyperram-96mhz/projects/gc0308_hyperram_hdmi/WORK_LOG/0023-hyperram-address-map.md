# 0023 — HyperRAM address units and two-slot map

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## Source of truth

The generated IP configuration in `main/gowin_cameradrive/src/hyperram_memory_interface/hyperram_memory_interface.ipc` is:

- `ADDRWIDTH=22`
- `BURST_MODE=32`
- `DQ_WIDTH=8`
- `PSRAM_WIDTH=8`
- `MEMORY_TYPE=W956x8MKY`
- `MEMORY_CLK=96`

The matching official document is Gowin **IPUG944-2.1E**, section 4.4.2 (pages 9–10):
- User `addr` is a word address; one address unit represents 16 bits = 2 bytes for a single PSRAM chip.
- For continuous read/write operations, the address progression is burst length / 2.
- For Burst Mode 32, this is 16 address units per operation.
- The IP data ports are 4*DQ_WIDTH bits; with DQ_WIDTH=8, `wr_data`/`rd_data` are 32 bits, matching the existing top-level.
- The document states the read/write command values are 0/1, respectively.

This matches the existing writer's eight 32-bit data words per Burst Mode 32 transaction and its +16 user-address increment. The second slot base can therefore be computed in the same 22-bit user-address units; no byte-address conversion is applied to the RTL base constant.

## Frame slot arithmetic

For 640x480 RGB565:

- Pixels/frame = 640 * 480 = 307,200.
- Bytes/frame = 307,200 * 2 = 614,400.
- 32-bit user words/frame = 614,400 / 4 = 153,600.
- 32-bit words per burst = 8.
- Bursts/frame = 153,600 / 8 = 19,200.
- User address increment per burst = 16.
- Address span/frame = 19,200 * 16 = 307,200 user-address units.
- One user-address unit = 2 bytes; span = 614,400 bytes.

Proposed contiguous map:

| Region | Base (22-bit user-address units) | End-exclusive |
|---|---:|---:|
| Frame slot A | 0 | 307,200 |
| Frame slot B | 307,200 | 614,400 |

The last burst command addresses are 307,184 for slot A and 614,384 for slot B. Each Burst Mode 32 command covers the corresponding 16-address-unit span. The map uses 614,400 of the 4,194,304 available 22-bit user-address units; this corresponds to 1,228,800 bytes across both slots, within the nominal 8 MB W956x8MKY capacity.

## Important interpretation

The 22-bit user address is a 16-bit-word address, not a byte address. Keep frame-slot base values in these user-address units. Do not pass byte offsets such as 614,400 directly as the second-slot base; the correct base is 307,200.

The IP internally maps user addresses to HyperRAM row/column fields; the application supplies the user address and does not need to construct physical row/column fields.

## Command-spacing note

IPUG944-2.1E Table 4-2 specifies a minimum Tcmd interval of 19 user clocks for Burst Mode 32 at HyperRAM speeds up to and including 166 MHz, and 24 user clocks above 166 MHz. The current 96 MHz configuration is in the <=166 MHz range. The existing 21-cycle read/write spacing is above the documented 19-cycle minimum, but this does not prove the complete read/write scheduler timing; turnaround, command/data overlap and actual generated-IP behavior still need to be handled and verified.

## Remaining work

- Use the two bases above in the frame-slot controller and ensure each transaction stays within its selected slot.
- Implement frame ownership: camera writes the back slot; HDMI reads the completed front slot; swap only at a safe frame boundary after write completion.
- Implement a single HyperRAM scheduler. Do not allow independent read/write FSMs to drive the IP interface.
- Track all read response beats before granting a write command, and respect documented Tcmd spacing.
- Direct board validation remains the agreed test strategy; no testbench will be added.
