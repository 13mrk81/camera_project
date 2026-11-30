# 0019 — Re-evaluate memory service budget for 30fps source / 60Hz HDMI

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Two useful service-rate estimates

The 0018 requirement interpretation yields 55.296 MB/s ideal aggregate payload:
- 18.432 MB/s writes for 30 camera frames/s.
- 36.864 MB/s reads for 60 HDMI refreshes/s, if the same stored frame is read once for each display refresh.

Two estimates can be compared against this requirement:

### Gowin IP guide estimate

For x8 DDR at 96 MHz:
- Raw PHY rate = 192 MB/s.
- Burst-32 efficiency listed by Gowin = 42%.
- Guide-level effective rate estimate = 80.64 MB/s.

For x8 DDR at 125.875 MHz:
- Raw PHY rate = 251.75 MB/s.
- At the same 42% guide-level efficiency = 105.735 MB/s.

These are not board measurements and assume the IP's published efficiency applies to the generated configuration.

### Current user-command cadence estimate

The original top's default write burst interval and HDMI read adapter command interval are both 21 usr_clk cycles. The IP guide states clk_out = Memory Clk / 2:
- At 96 MHz Memory Clk, usr_clk is nominally 48 MHz.
- Eight 32-bit words (32 bytes) per 21 cycles corresponds to about 73.14 MB/s.
- At 125.875 MHz Memory Clk, usr_clk is nominally 62.9375 MHz.
- Eight 32-bit words per 21 cycles corresponds to about 95.90 MB/s.

This cadence estimate is a simplified upper service-rate model. It does not include additional stalls, FIFO waits, command turnaround, refresh, arbitration, or controller-specific timing. It is useful because it exposes the consequence of the current 21-cycle scheduling parameters.

At 96 MHz, the 55.296 MB/s payload target would consume roughly 75.6% of the simplified 73.14 MB/s command-cadence estimate. At 125.875 MHz, it would consume roughly 57.7% of the 95.90 MB/s estimate.

## Clock candidate reassessment

The two-PLL candidate (retain 8->24 MHz camera/control PLL; use the second PLL from 27 MHz HDMI reference to 125.875 MHz; regenerate HyperRAM IP for 125.875 MHz; derive 25.175 MHz pixel clock with CLKDIV /5) now has a stronger bandwidth rationale because the current HDMI mode refreshes at approximately 60Hz while the sensor provides 30 unique frames/s.

The official IP guide lists W956x8MKY maximum operating frequency 200 MHz and gives 50–166 MHz as a supported Memory Clock parameter range in the relevant configuration table. 125.875 MHz is inside that documented range, but the installed Gowin V1.9.11.03 Education generator and exact legacy IP version must be checked locally. The current generated IP remains configured for 96 MHz and must not be driven at 125.875 MHz without regeneration.

If the memory clock is changed, usr_clk also changes from 48 MHz to approximately 62.9375 MHz. To preserve the same real-time command spacing, a 21-cycle interval at 48 MHz (437.5 ns) would correspond to about 27.5 cycles at 62.9375 MHz. Do not blindly retain 21 cycles; derive intervals from measured controller timing and the intended safety margin.

## Unresolved architecture issue

The original write FSM and new continuous frame reader are not yet integrated behind a shared command scheduler. A single HyperRAM IP user interface cannot be driven independently by both engines. Sustained operation requires a defined arbitration/ownership scheme and a frame-buffer policy that prevents read/write collisions. The current branch does not yet prove simultaneous 30fps capture and 60Hz HDMI replay.

## Current conclusion

- The 96 MHz configuration may be adequate, but its simplified command cadence has limited margin for the 55.296 MB/s target.
- 125.875 MHz is a credible candidate for additional throughput and clock sharing, provided the IP is regenerated and all cycle parameters are recalculated.
- Do not change clocks until local IP regeneration, timing constraints, HyperRAM self-test and throughput measurement are available.
- No RTL or clock configuration changed in this entry. No simulation, synthesis, P&R or board test was run.
