# 0018 — Distinguish camera frame rate from HDMI refresh rate

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Source-code inspection

The current HDMI stream wrapper, src/hdmi_core/svo_stream_tx.v, sets:
- SVO_MODE = "640x480V"
- SVO_FRAMERATE = 60

The matching src/hdmi_core/svo_defines.vh timing table for 640x480V specifies:
- Horizontal: 640 active + 16 front porch + 96 sync + 48 back porch = 800 total pixels.
- Vertical: 480 active + 10 front porch + 2 sync + 33 back porch = 525 total lines.
- Total pixels per display frame = 800 * 525 = 420,000.
- At 60 frames/s, pixel clock = 25.2 MHz nominal (the Sipeed clock configuration is 25.175 MHz, yielding approximately 59.94 Hz).

The GC0308 is specified for VGA 30 fps at a 24 MHz input clock. The current original camera clock is 24 MHz and should be retained unless the sensor setup is deliberately revalidated.

## Consequence for the 30 fps requirement

There are two distinct rates:
- Camera source: 30 unique frames/s.
- HDMI raster: approximately 60 display refreshes/s in the current SVO configuration.

A common and compatible approach is to repeat each captured camera frame for two HDMI refreshes. This keeps the HDMI output timing at its current 640x480V ~60Hz mode while the source content changes at 30fps.

If the frame is read from HyperRAM once per display refresh, the memory payload becomes:
- Write: 614,400 bytes * 30 = 18.432 MB/s.
- Read: 614,400 bytes * 60 = 36.864 MB/s.
- Aggregate ideal payload: 55.296 MB/s, before command, refresh, turnaround and other overhead.

This is higher than the 36.864 MB/s estimate for one read per source frame in WORK_LOG/0016. It remains below the rough 80.64 MB/s estimate for 96 MHz x8 DDR and 42% burst-32 efficiency, but the margin is now much less generous and must be measured with the actual scheduler.

## Current RTL gap

The current rgb565_fifo_stream adapter consumes exactly one frame and enters ST_DONE. It does not autonomously replay the same frame for a second 60Hz display refresh. The frame reader also has not yet been integrated into a continuous capture/write/read loop. Therefore, the existing branch does not yet implement the 30fps camera / 60Hz HDMI frame-repeat behavior.

The alternative would be to define a custom 640x480 30Hz HDMI timing. That is not assumed here because sink compatibility, TMDS minimum-rate constraints and clock generation would need separate validation. Retain the known Sipeed 60Hz mode as the compatibility baseline unless the requirement explicitly calls for a 30Hz HDMI refresh.

## Current conclusion

- Interpret 30fps as the GC0308 source-frame rate for now.
- Preserve the SVO 60Hz HDMI timing and plan for each source frame to be displayed twice.
- Update the sustained memory budget to 55.296 MB/s ideal aggregate if the design reads the full frame on every display refresh.
- This is a requirement-level finding; no RTL changed and no simulation, synthesis, P&R or board test was run.
