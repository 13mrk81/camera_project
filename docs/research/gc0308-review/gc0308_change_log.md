# Changes from the supplied camera_interface

## Register writes

The input ROM contains 240 transactions. The delivered ROM contains 222 after removing 21 disputed writes and adding three documented mode writes. One original write moved. All retained register values and all other relative ordering are preserved. The audit gives both ROM indices for every retained entry. [Full comparison](gc0308_register_audit.md)

| Stage / page | Address | Previous | Delivered | Engineering reason |
|---|---:|---|---|---|
| Pre-table reset | FE | F0 | 80 | Keep bit 7 set, clear NA bits 6:5, assert active-low CISCTL restart through bit 4, select bank 0. Use the reset word from Espressif's DVP settings, retain the original 80 ms recovery delay and explicitly select page 0 afterward. DS p.13. |
| P0 | 23 | 00 at index 133 | 00 at index 31 | Establish normal effects before enabling the output pads. Check all three defined effect bits, mask 07. DS p.14. |
| P0 | 2E | absent | 00 | Explicitly disable the two test image selectors and skin map. Compile-time diagnostic profile uses 01, mask 0B. DS pp.16–17. |
| P0 | 46 | absent | 00 | Explicitly disable the secondary crop. Geometry comes from the full processing window. Verify bit 7. DS p.17. |
| P1 | 54 | absent | 11 | Explicit 1:1 VGA subsampling in both Linux and esp32-camera. The published reset byte is 03. Set before leaving bank 1 and verify on bank 1. DS p.28. |
| P0 | 33, 34, 35 | 28, 2A, 28 | omit writes | DS p.17 labels the three **current** channel offsets RO. BLK remains enabled and the writable manual offsets remain zero. Both driver tables attempt these writes. Their effect on this sensor revision requires measurement. |
| P0 | 52 | 41 | omit write | DS p.18 identifies AEC-controlled postgain and labels it RO with a manual-mode qualification. AEC is enabled in the intended operating mode. Do not compare the resulting gain to a boot seed. |
| P0 | 9F–AF | 10 20 38 4E 63 76 87 A2 B8 CA D8 E3 EB F0 F8 FD FF | omit all 17 writes | DS p.23 labels each RGB knee RO. The supplied values match the representable published defaults except for the ambiguous AB entry. A hardware dump can settle the actual curve. Preserve writable Y gamma C0–CC. |
| Verification | FE | no transitions | 01 then 00 | Select each bank before its checks. The final dedicated 24 read executes in bank 0. |

RGB565 was already set to A6. Data enables 25=0F, sync/delay 26=03, divider 28=00, sensor window, blanking and the private page-1 tuning values are retained. The change to readable-mode verification provides new evidence about all three effects. It does not establish the cause of the originally reported image.

## RTL changes

- Added per-register expected data, mask and page. The 27-entry verification list is followed by the dedicated A6 read. Registers with reserved or unimplemented bits use masked equality. Exposure, current black offsets and live AWB/post gains are excluded. The format byte has eight documented fields/bits and is checked in full.
- Kept the original FSM ordinal assignments for GAO and appended the verification-page wait state. Widened the verification index to five bits and added static checks that both table-end sentinels fit their GAO probes. Record bank, known-bank flag, register, expected byte, actual byte, actual-valid flag, mask and issuing WAIT state for failures. The reason code distinguishes an ID mismatch, slave NACK, compare failure, bad final format and timeout.
- Added a 100 ms no-done watchdog in transaction wait states. Defaults still use one FPGA reset interval and two settling delays. Fractional clock counts now round up. The arithmetic divides before multiplying to avoid overflow at the normal 24 MHz setting.
- Capture reset asserts asynchronously into its two-flop PCLK reset synchronizer and releases synchronously. A stopped sensor clock can no longer hide a full reset pulse. Capture also waits for a positively synchronized pass or fail after done, so differing synchronizer latency cannot turn an unsettled pass into a reported failure.
- Added the local `C_CONTINUOUS_CAPTURE` choice. The default retains one-shot behavior. In continuous mode a clean frame end arms the next frame and errors still latch. The receiver uses its original rising-edge DVP sampling, active levels and counter limits. The existing entity, Gowin preservation attributes and I²C component binding remain compatible with the supplied interface.
- Added an isolated simulation-only master and sequence/byte-stream bench, plus a trace check for the GAO error context. Only `camera_interface.vhd` belongs in the board's synthesis sources.
