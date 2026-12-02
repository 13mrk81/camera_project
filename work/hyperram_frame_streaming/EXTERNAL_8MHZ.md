# GC0308 HDMI with an external 8 MHz reference

This build uses FPGA pin 10 for the external 8 MHz clock. The pin is
configured as a 3.3 V logic input and is also connected to the board's MODE
circuit and LED. Use the existing external oscillator connection and common
ground. The 8 MHz signal must be present to start the camera and HyperRAM.
The onboard 27 MHz oscillator on pin 45 enables HDMI independently.
[Sipeed Tang Nano 4K schematic](https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_4k_schematic.pdf).

The memory PLL multiplies 8 MHz by 12. Its 96 MHz output clocks the
existing HyperRAM wrapper, and its divide-by-four output supplies 24 MHz
to both the sensor XCLK and the SCCB controller. The HyperRAM user clock
is 48 MHz. The HDMI PLL retains 126 MHz for serialization and 25.2 MHz
for the 640×480 raster. Camera samples are captured on the PCLK the
camera returns.

Open `gc0308_live_hdmi.gprj` in Gowin 1.9.11.03 Education to rebuild, or
use `gw_sh build_live.tcl`. Program `gc0308_key2_green_hdmi.fs` in SRAM mode.

The camera and memory start automatically when the PLLs lock and S2 is
released. Holding S2 on FPGA pin 15 (`key2_n`) resets the SCCB controller,
HyperRAM and both frame FIFOs, while the HDMI raster continues with a solid
green active area. Releasing S2 repeats setup and readback. With S2 released,
the raster also stays green through missing camera XCLK, failed SCCB, or
missing complete DVP frames. It switches to the camera at the start of an
HDMI frame once a complete capture has been stored and prefetched.

Page 0 register 0x24 is written and verified as 0xA6. The camera transfers
each RGB565 pixel high byte first on D7 through D0. HyperRAM stores two
pixels per 32-bit word, with the left pixel in bits 31 through 16. The
replay block expands the red and blue five-bit fields and the green six-bit
field to eight bits using high-bit replication. The HDMI lanes transmit
blue, green and red on lanes 0, 1 and 2. [GC0308 format documentation](https://m5stack.oss-cn-shenzhen.aliyuncs.com/resource/docs/datasheet/core/K128%20CoreS3/GC0308.PDF#page=15) ·
[Linux GC0308 driver and byte order](https://github.com/torvalds/linux/blob/master/drivers/media/i2c/gc0308.c)

## Signal checks when the screen stays green

| Probe or stage | What this design expects |
| --- | --- |
| FPGA 10, external reference | 8 MHz with a clean 3.3 V logic swing, measured at the FPGA-side pin |
| FPGA 33, P3 contact 13 | 24 MHz XCLK at the camera |
| FPGA 44 and 46, P3 contacts 5 and 3 | Open-drain SCCB starting automatically. Device address 0x21, wire bytes 0x42 and 0x43, ACKs and chip ID 0x9B |
| FPGA 41, P3 contact 17 | PCLK from the camera after its DVP outputs are enabled |
| FPGA 42 and 43, P3 contacts 9 and 7 | HREF and VSYNC active high. 1,280 PCLK samples per active row and 480 active rows per frame |
| D0 through D7 | P3 contacts 19, 21, 22, 20, 18, 16, 14 and 12 map to FPGA pins 17, 19, 20, 18, 16, 23, 39 and 40 |
| HyperRAM | Calibration must complete before admission. A malformed or overflowing frame is discarded and the next complete frame can be accepted |
| HDMI | A complete stored frame is selected at vertical blanking and appears at the next scan. HDMI timing stays active while S2 is held or the camera is unavailable |

The source opens after mode readback and does not wait for a particular
measured frame period. The capture block still verifies complete line and
frame geometry. Use the P3 connector with a compatible 24-pin DVP module.
The actual clocks, SCCB and pixel traffic need a physical measurement
to establish which stage caused the prior board symptom.

## Build and regression results

Gowin EDA used placement 1 and routing 1. The final implementation report
has zero setup and hold violations. Worst setup, hold, recovery and removal
slack are 0.162 ns, 0.479 ns, 0.555 ns and 1.158 ns respectively.
The CST places the camera-session and HDMI reset-release registers to
meet timing while retaining the original HyperRAM implementation.

Gowin reports PR1014 for the path from pin 10. It uses general routing to
the memory PLL because pin 10 is a MODE pin. The report still identifies
the 8 MHz input, 96 MHz PLL output and 24 MHz camera clock with their
intended frequencies. The physical clock signal and lock condition must
be checked on the board.

SCCB was simulated with a 24 MHz reference, an injected NACK and an
incorrect register readback. With vendor clock, memory and PHY models,
the live top also passed the green-before-clock, S2 hold and SCCB restart
tests. The 48 MHz PCLK data-path test asserted reset mid-scan, checked that
the green background and raster timing continued, then verified every
pixel of the first new frame and its two TMDS scans. The generated HyperRAM
wrapper is byte-identical to the original.

```sh
sh sim/run_live_config.sh -gG_FULL_REFERENCE=true -gG_DIRECT=true -gG_INJECT_ERRORS=true
sh sim/run.sh -gG_START_DELAY_US=80000 -gG_RUN_FRAMES=2 -gG_READ_DELAY=12 \
  -gG_FAST_DVP=true -gG_LIVE_MODE=true -gG_VERIFY_RESTART=true
```

The nominal camera cadence is 30 fps at 24 MHz XCLK. The 640×480 HDMI raster
refreshes at 60 Hz. The physical board and sensor cadence are unmeasured.
