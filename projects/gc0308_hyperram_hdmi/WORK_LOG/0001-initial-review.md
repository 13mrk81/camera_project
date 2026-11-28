# Work Log 0001 — Initial Review and Recovery Baseline

Date: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`  
Activity: resumed previous integration work, re-audited source baselines, established persistent recovery records.

## 1. Starting point

Previous work had:
- inspected the GC0308 + HyperRAM project and the Sipeed `camera_hdmi` example;
- created an initial integration audit;
- identified OV2640/GC0308 incompatibility and pin conflicts;
- identified the protected Sipeed frame-buffer IP;
- not yet implemented an integrated RTL top.

The previous state was incomplete as a durable workflow record: no chronological session log or single resume pointer existed, and the old project folder used mixed/uppercase naming.

## 2. Repository review performed

Reviewed the current feature-branch history and project tree, plus source files from `main`:
- GC0308 project top, camera interface, RGB565 packer, HyperRAM controller configuration, PLL configuration and pin/SDC constraints;
- Sipeed camera-HDMI top, frame-buffer wrapper/configuration, HyperRAM controller configuration, PLL configurations, pin and SDC constraints;
- existing repository research notes comparing the synthetic and GC0308 storage ingress paths.

The existing research report `docs/research/HYPERRAM_DATA_PATH_COMPARISON.md` was found and is treated as supporting evidence, not duplicated.

## 3. Findings added/corrected

1. GC0308 input is an 8-bit byte stream; Sipeed frame-buffer input is 16-bit pixel data. A dedicated byte-pair-to-pixel boundary is required if that frame buffer is used.
2. Sipeed camera RTL contains OV2640-specific configuration and a 10-bit data path. It is not a GC0308 capture implementation.
3. The Sipeed frame-buffer wrapper is encrypted/protected; internal CDC, scheduling, overflow and arbitration behavior cannot be established from source.
4. HyperRAM configurations differ even though the memory part is the same:
   - GC0308 project: 96 MHz, burst mode 32;
   - Sipeed project: 159 MHz, burst mode 128.
   Therefore the memory controllers are not assumed interchangeable.
5. Sipeed HDMI output uses 720p timing (74.25 MHz pixel clock, 371.25 MHz serializer clock in the checked PLL configuration), while the camera frame is 640x480.
6. Pin conflict is explicit: pin 32 is old UART TX vs Sipeed TMDS data[1]; pin 35 is old 8 MHz reference clock vs Sipeed TMDS data[2]. Sipeed's main clock input is pin 45.
7. Existing source-level diagnostics in the Sipeed top (including `key_flag` redeclaration and width/constraint warnings) must be corrected deliberately if that code is retained.
8. The Sipeed `video_top.v` references `sys_resetn` without an explicit declaration in the inspected source; this requires correction in a derived top, not silent reliance on implicit-net behavior.

## 4. Work performed in this session

- Re-reviewed previous integration audit and repository source history.
- Confirmed the case-sensitive path issue and established the canonical lower-case project path `projects/gc0308_hyperram_hdmi/`.
- Added project README, detailed review/integration plan, current-state resume file and this chronological log entry.
- Kept the reference snapshots unchanged.
- No integrated RTL was written in this session.

## 5. Verification

| Activity | Result |
|---|---|
| GitHub source/tree inspection | Completed |
| Interface/configuration source review | Completed for listed files |
| RTL simulation | Not run |
| Gowin elaboration/compile | Not run |
| Synthesis | Not run |
| Place & Route | Not run |
| Tang Nano 4K hardware test | Not run |

No claim of functional integration or build success is made.

## 6. Next work session

Start with `WORK_LOG/CURRENT_STATE.md`. Then compare both HyperRAM wrappers at the exact user-side ports and derive the capture/display bandwidth and operation mode before selecting the memory architecture.
