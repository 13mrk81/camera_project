# Candidate Current State — Resume Here

Last updated: 2026-11-29  
Branch: `feature/gc0308-hyperram-hdmi`  
Base commit: `328bc97b0abf528b27de48603624306e0034265b`  
Status: **logic-corrected release candidate; not build- or hardware-signed-off**

## Confirmed critical issue
The previous top-level used `clk8` from FPGA pin 10. Tang Nano 4K uses pin 10 for the onboard LED and pin 45 for the board clock reference. Reset deassertion was clocked by `clk8`, preventing reset release if no clock appeared on pin 10. Candidate now uses `hdmi_ref_clk` on pin 45 for reset release and both PLL inputs.

## Candidate clock plan
- board reference: 27 MHz, pin 45
- camera PLL: 27 -> 24 MHz; staged candidate ratio 8/9, must regenerate/verify
- video PLL: 27 -> 126 MHz
- CLKDIV /5: 25.2 MHz pixel clock
- SVO: 640x480V; totals 800×525; nominal 60 Hz
- HyperRAM: regenerate at 126 MHz; confirm actual user clock from IP

## Candidate-only RTL corrections
- top-level: remove clk8, use hdmi_ref_clk, add camera-PCLK reset synchronizer.
- camera_interface: direct entity binding for I2C controller with complete port map.
- camera PLL wrapper + IPC: staged 27→24 MHz.
- video PLL IPC: aligned to 126 MHz.
- CST/SDC: remove pin10 clock assignment; generated clocks remain to be verified.

## Reset input constraint
Pin 15 (`key2_n_i`) uses internal pull-up as in the Sipeed key reference; see audit report and work log 0029.

## Project manifest order
The Candidate GPRJ now lists direct dependencies before users: I2C master before camera interface and the top-level after its RTL dependencies. See WORK_LOG/0028-explicit-project-dependency-order.md.

## Build blockers
1. Regenerate both PLL IPs with Gowin IDE and confirm the actual wrapper parameters.
2. Regenerate HyperRAM IP from 126 MHz IPC. Existing protected VHDL is old 96 MHz and disabled.
3. Enable only the regenerated HyperRAM output in GPRJ.
4. Compile, synthesize, P&R, inspect warnings/timing and review CDC.

## Hardware release gates
- measure 27 MHz, 24 MHz, 126 MHz, 25.2 MHz and serializer 5:1 relation.
- check GC0308 ID and mode register readbacks.
- check 480 lines/frame and 1280 bytes/line.
- validate HyperRAM init, BL32 beat count, command timing and readback.
- verify TMDS clock, monitor lock and stable image.
- verify 30 unique camera fps / replay near 60 Hz.

## Memory / workflow rule
This candidate directory is the source of truth for future work:
- `AUDIT_REPORT_FA.md`
- `RELEASE_CHECKLIST.md`
- `WORK_LOG/0027-full-repository-audit-and-clock-source-fix.md`
- this file

Every future action must be logged in this directory. After each IDE/board step append a numbered entry and update this file and checklist with observed evidence. Do not mark an unperformed test as passed.


## HDMI differential-output connectivity
The candidate now exposes both TMDS polarities at the top-level: `O_tmds_clk_p/n` and `O_tmds_data_p/n[2:0]`. Each ELVDS_OBUF `OB` output is mapped directly to its N port; prior internal *_unused nets were removed. See work-log 0030. Gowin must still confirm no PA2014 warnings/errors during synthesis/P&R.


## GC0308 frame-rate status
The Candidate verifies HBLANK/VBLANK and exposure/anti-flicker profile registers 0x01, 0x02, 0x0F, and 0xE2–0xEB by readback. The datasheet's VGA 30 fps is a maximum at 24 MHz, while Linux documents AEC/exposure-dependent frame periods. Current profile leaves AEC enabled. Fixed 30 unique fps is **not confirmed** until VSYNC period is measured over time under representative lighting. See work-log 0031.


## HyperRAM protocol audit status
Static comparison with Gowin IPUG944-2.1E confirms: 22-bit user address is in 16-bit words (2 bytes/unit), BL32 on x8 yields 8×32-bit beats, address increment 16, command minimum interval 19 user clocks up to 166 MHz, and user clk_out is Memory Clk/2. At 126 MHz Memory Clk the expected user clock is 63 MHz; the current 21-cycle scheduler interval has a nominal 2-cycle margin. Ideal command-cadence estimate is 96 MB/s versus 55.296 MB/s target payload. This is not a measurement; the protected generated IP is stale 96 MHz and must be regenerated before verifying exact handshake/beat timing. See work-log 0032.
