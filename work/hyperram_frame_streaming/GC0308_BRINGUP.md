# GC0308 bring-up image

Program `gc0308_bringup.fs` in SRAM mode on Tang Nano 4K. Connect the
GC0308 through the wiring documented in [GC0308_LIVE.md](GC0308_LIVE.md).
The first complete replay takes over the screen. Before then, allow a few
seconds and record the stable color.

| Color | Meaning |
| --- | --- |
| Dark gray | Sensor configuration is in progress |
| Red | SCCB failed or a transaction did not receive all ACKs |
| Orange | Chip ID or a register value did not match when read back |
| Magenta | The sensor did not supply the expected sync transitions |
| Blue | The measured frame cadence missed the 30 fps target |
| Green | Camera configuration passed and HyperRAM is awaiting calibration |
| Cyan | Configuration and calibration passed and the first complete frame is pending |
| Yellow | A capture, memory or display error occurred before the first replay |

S2 restarts the design when released. If the same check fails again, the
screen returns to the same diagnostic color. Glow and flashing on the LED
follow the live design. A television reporting No Signal has not displayed
any of the diagnostic colors.

The screen reports the FPGA's observations. The physical board and camera
must be tested together to identify the wiring or sensor cause.
