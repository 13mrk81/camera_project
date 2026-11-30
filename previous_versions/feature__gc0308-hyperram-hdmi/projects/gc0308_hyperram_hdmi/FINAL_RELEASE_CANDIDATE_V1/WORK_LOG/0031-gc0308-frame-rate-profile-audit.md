# 0031 — GC0308 frame-timing profile readback and fps qualification

Date: 2026-11-29  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Reference comparison
- GalaxyCore GC0308 datasheet specifies up to 30 fps in VGA at 24 MHz.
- Linux GC0308 driver identifies registers 0x01/0x02 as HBLANK/VBLANK, models frame time from blanking and exposure, and explicitly notes that frame rate varies with exposure/AEC and ambient light.
- Espressif `esp32-camera` default settings and `esp-video-components` mode-specific settings were compared. The newer Espressif component declares one tuned 640x480 RGB565 mode as 16 fps at 20 MHz XCLK. That is a separate profile, not a reason to assume this Candidate has that rate or extrapolate it linearly.
- Candidate runs XCLK=24 MHz, enables AEC through the register profile, and preserves the GC0308 default tuning; actual frame rate remains a measurement item.

## Change
Expanded `C_VERIFY_TABLE` to read back HBLANK `0x01=0x32`, VBLANK `0x02=0x0C`, VB/HB timing mode `0x0F=0x01`, and exposure / anti-flicker thresholds `0xE2–0xEB`. Existing checks for chip ID, window size, orientation, DVP enable, sync polarity, and divider remain.

## Engineering conclusion
The datasheet value "30 fps at 24 MHz VGA" is a maximum capability, not a fixed frame-rate guarantee. With AEC enabled, frame period can vary with exposure and ambient light. The branch target remains 30 unique fps, but Candidate does not claim it until measured VSYNC period confirms it. A strict fixed rate requires sensor-specific exposure/blanking evaluation, not guessed register edits.

## Validation
Static source update only. Extended register readback has not yet been run on the board; no measured fps result is available.
