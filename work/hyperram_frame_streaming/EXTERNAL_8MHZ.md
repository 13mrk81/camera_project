# GC0308 HDMI with an external 8 MHz reference

This build uses FPGA pin 10 for the external 8 MHz clock. The pin is
configured as a 3.3 V logic input and is also connected to the board's MODE
circuit and LED. Use the existing external oscillator connection and common
ground. The 8 MHz signal must be present for startup. The onboard 27 MHz
oscillator on pin 45 continues to provide the HDMI PLL reference.
[Sipeed Tang Nano 4K schematic](https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_4k_schematic.pdf).

The memory PLL multiplies 8 MHz by 12. Its 96 MHz output clocks the
existing HyperRAM wrapper, and its divide-by-four output supplies 24 MHz
to both the sensor XCLK and the SCCB controller. The HyperRAM user clock
is 48 MHz. The HDMI PLL retains 126 MHz for serialization and 25.2 MHz
for the 640×480 raster. Camera samples are captured on the PCLK the
camera returns.

Open `gc0308_live_hdmi.gprj` in Gowin 1.9.11.03 Education to rebuild, or
use `gw_sh build_live.tcl`. Program `gc0308_ext8_hdmi.fs` in SRAM mode.
S2 restarts the design on release.

## Signal checks if the screen stays black

| Probe or stage | What this design expects |
| --- | --- |
| FPGA 10, external reference | 8 MHz with a clean 3.3 V logic swing, measured at the FPGA-side pin |
| FPGA 33, P3 contact 13 | 24 MHz XCLK at the camera |
| FPGA 44 and 46, P3 contacts 5 and 3 | Open-drain SCCB starting automatically. Device address 0x21, wire bytes 0x42 and 0x43, ACKs and chip ID 0x9B |
| FPGA 41, P3 contact 17 | PCLK from the camera after its DVP outputs are enabled |
| FPGA 42 and 43, P3 contacts 9 and 7 | HREF and VSYNC active high. 1,280 PCLK samples per active row and 480 active rows per frame |
| D0 through D7 | P3 contacts 19, 21, 22, 20, 18, 16, 14 and 12 map to FPGA pins 17, 19, 20, 18, 16, 23, 39 and 40 |
| HyperRAM | Calibration must complete before admission. A malformed or overflowing frame is discarded and the next complete frame can be accepted |
| HDMI | A complete stored frame is selected at vertical blanking and appears at the next scan. The VGA raster stays black before the first replay |

The source opens after mode readback and does not wait for a particular
measured frame period. The frame reader still verifies complete line and
frame geometry. Use the P3 connector with a compatible 24-pin DVP module.
The actual clocks, SCCB and pixel traffic need a physical measurement
to establish which stage caused the prior board symptom.

## Build and regression results

Gowin EDA used placement 0 and routing 0. The final implementation report
has zero setup and hold violations. Worst setup, hold, recovery and removal
slack are 0.476 ns, 0.512 ns, 0.091 ns and 0.823 ns respectively.

Gowin reports PR1014 for the path from pin 10. It uses general routing to
the memory PLL because pin 10 is a MODE pin. The report still identifies
the 8 MHz input, 96 MHz PLL output and 24 MHz camera clock with their
intended frequencies. The physical clock signal and lock condition must
be checked on the board.

SCCB was simulated with a 24 MHz reference, an injected NACK and an
incorrect register readback. The 48 MHz PCLK data-path test checked a
full VGA frame through the modeled HyperRAM port and two HDMI scans.
The generated HyperRAM wrapper is byte-identical to the original.
