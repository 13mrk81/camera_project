# 0027 — Full repository audit and clock-source correction

Date: 2026-11-29  
Branch: `feature/gc0308-hyperram-hdmi`  
Base commit: `328bc97b0abf528b27de48603624306e0034265b`  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Work performed
- Inspected GPRJ, top-level, CST, SDC, PLL/CLKDIV wrappers and IPC.
- Inspected camera register sequence, I2C master, DVP capture, RGB565 packer, async FIFOs, HyperRAM writer/reader/arbiter, slot manager and RGB565 stream adapter.
- Compared board pinout and HDMI topology with Sipeed Tang Nano 4K official `hdmi_720p` and `camera_hdmi` examples.
- Cross-checked GC0308 register definitions against Espressif and Linux mainline sources.
- Checked the timing/clock intent against Gowin PLL/OSER10 documentation.

## Findings
1. **Critical No Signal root cause:** `clk8` was constrained to FPGA pin 10. Tang Nano 4K pin 10 is the onboard LED; the board clock reference is pin 45. Reset deassertion itself was clocked by `clk8`, therefore reset could remain asserted and prevent CLKDIV/pixel/TMDS startup.
2. Video PLL static selectors yield 126 MHz (27×14/3) while previous IPC/comments said 125.875 MHz. Candidate aligns IPC and clock naming to 126 MHz.
3. Camera PLL wrapper expected 8 MHz from the invalid pin-10 net. Candidate stages 27→24 MHz values and requires formal Gowin regeneration.
4. Packer, input FIFO write side and camera-domain CDC source reset were directly driven by reset deasserted in another domain. Candidate adds cam_pclk synchronous release.
5. I2C component declaration omitted outputs present on current entity. Candidate changes to direct entity instantiation and maps all ports.
6. HyperRAM generated VHDL is stale 96 MHz and disabled. It must be regenerated before compile.
7. SDC does not yet constrain generated clocks or measured camera PCLK.
8. SVO default is 640x480V, 800×525, nominal 60 Hz—not 720p.

## Candidate changes
- Removed top-level clk8 port; reset synchronizer and both PLL inputs use hdmi_ref_clk/pin45.
- Renamed internal video clock clk125875 to clk126.
- Removed pin10 clock constraint; preserved Sipeed TMDS pairs.
- Added camera PCLK-domain reset synchronizer.
- Replaced I2C component instantiation with direct entity instantiation.
- Updated camera PLL wrapper/IPC candidate settings to 27→24 MHz.
- Aligned video PLL IPC to 126 MHz.
- Rewrote SDC comments to make generated-clock work explicit.
- Added audit report, IP regeneration guide, release checklist and current-state file.

## Validation status
Static source inspection and string-level consistency checks only. No Gowin compile, synthesis, P&R, timing/CDC closure, regenerated HyperRAM IP, or physical board test was performed. This commit does not claim build success or hardware sign-off.

## Next action
Follow `RELEASE_CHECKLIST.md` A→F. After each real IDE/board action append a numbered log and update `WORK_LOG/CURRENT_STATE.md`. Keep the checklist truthful.
