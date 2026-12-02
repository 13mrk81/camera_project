# GC0308 live capture implementation log

## 2026-12-02 — Baseline and sensor investigation

- Started from `57e2491` on `work/hyperram-frame-streaming`. Reviewed the
  historical `gowin_cameradrive` single-frame controller, the UART diagnostic
  sequence, Test 2 and Test 4's real-timing payload substitution, and the
  GC0308 HDMI release candidate on `feature/gc0308-hyperram-hdmi`.
- Test 5 in the archived Test 4 work log reports a physical pass for a
  32-byte PCLK-to-FIFO-to-UART transfer. The earlier full-frame experiments
  report failing CRC/readback or incomplete UART data. These establish the
  old wiring and useful prior observations without establishing live VGA
  throughput. [Historical test log](https://github.com/13mrk81/camera_project/blob/57e2491/previous_versions/feature__test-a2-gc0308-hsync/Three_Test_Camera_HyperRAM/test_4/TEST_LOG.md).
- Compared the production SCCB table with the GalaxyCore datasheet and the
  Linux and Espressif drivers. The chip ID is 0x9B at address 0x21, writes
  use wire address 0x42, and register reads use repeated START then 0x43.
  Linux documents the RGB565 stream as big-endian byte order. The
  programmed 648×488 sensor window gives 640×480 active pixels.
  [GalaxyCore datasheet](https://m5stack.oss-cn-shenzhen.aliyuncs.com/resource/docs/datasheet/core/K128%20CoreS3/GC0308.PDF),
  [Linux GC0308 driver](https://github.com/torvalds/linux/blob/master/drivers/media/i2c/gc0308.c),
  [Espressif GC0308 profile](https://github.com/espressif/esp32-camera/blob/master/sensors/private_include/gc0308_settings.h).
- The older branch used P0:0x26=0x03. The active-high sync and existing
  clock polarity stay in the profile. Bits [5:4] are enabled in 0x33
  to provide PCLK around HSYNC/VSYNC, bit [3] remains clear for no
  horizontal blanking gate, and XCLK/PCLK divider 0x28 remains zero.
  The input registers sample rising PCLK as in the repository. Some ESP32
  ports use a slower PCLK divider for their own receiver limits.
  [GC0308 sync-mode register](https://m5stack.oss-cn-shenzhen.aliyuncs.com/resource/docs/datasheet/core/K128%20CoreS3/GC0308.PDF#page=15),
  [Espressif divider implementation](https://github.com/espressif/esp32-camera/blob/master/sensors/gc0308.c).
- Read the Sipeed reference pin assignment, schematic revision 3603, and Gowin
  part documentation. Pin 45 is the onboard 27 MHz oscillator, pin 10 is the
  status LED, and pin 35 belongs to HDMI. The schematic shows DS3 with its
  anode connected to the FPGA MODE signal, so DS3 lights at a logic high. The delivered design drives that LED
  low when a fault is detected. The XCLK pad is in the 2.5 V bank, SCCB pull-ups are to 2.5 V,
  and the repository's PIXDATA0..7 pads are in the 1.8 V bank.
  The P3 OV2640 D0..D7 lanes map to PIXDATA2..9. The project keeps the
  repository GC0308 wiring for PIXDATA0..7.
  [Board schematic](https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_4k_schematic.pdf),
  [Sipeed camera example constraints](https://github.com/sipeed/TangNano-4K-example/blob/main/camera_hdmi/src/dk_video.cst),
  [Gowin GW1NSR part datasheet](https://www.gowinsemi.com/upload/database_doc/1807/document/684c55d26c6dd.pdf).
- Reviewed public reports of GC0308 RGB565 color displacement after missing
  capture bytes, including a report tagged VGA, XCLK 24 MHz. The reported
  PSRAM DMA mechanism is platform-specific. It confirms the diagnostic
  value of byte and line counts before frame publication.
  [Espressif capture report](https://github.com/espressif/esp32-camera/issues/867),
  [System reproduction](https://github.com/78/xiaozhi-esp32/issues/2294).

## Design changes

- Added a live Gowin manifest beside the synthetic one. The 27→126→42→96
  PLL cascade supplies 24 MHz XCLK, 48 MHz HyperRAM user clock and
  25.2 MHz HDMI pixel clock using the two PLLs already in the board build.
- Added configuration gating. The controller waits for XCLK stabilization,
  reads ID, soft-resets the sensor, loads the full two-page ISP/analog table,
  and verifies mode-defining registers. Bus operations require all three ACKs.
  A failed transfer or readback restarts the full sequence up to two times.
  The bus remains open drain. Data is sampled after synchronizing SDA/SCL
  in the controller domain.
- The previous register table allowed exposure-dependent frame length.
  Selected manual 240-line exposure with automatic white balance retained.
  The datasheet gives row length in internal units as HBLANK + 42 + 648 + 4
  and frame length in rows as VBLANK + 488 when exposure fits in the frame.
  Measure eight HREF intervals as a group to estimate actual row length.
  Start with 800 internal units and choose HBLANK to put the measured row
  close to 1,600 XCLK periods. Measure again and choose integer VBLANK for
  800,000 XCLK periods per frame. Read back 0x01, 0x02 and both nibbles of
  0x0F for each tuning step. After settling, three observed VSYNC periods
  within ±0.333% admit capture. This approach treats the internal timing
  rate and returned PCLK as independent of the assumed XCLK value.
  [GalaxyCore row and frame timing](https://m5stack.oss-cn-shenzhen.aliyuncs.com/resource/docs/datasheet/core/K128%20CoreS3/GC0308.PDF#page=9).
- Registered RGB565 data and both sync pins together on actual cam_pclk.
  Synchronous reset release and inactive-VSYNC observation protect the
  first complete frame boundary. Exact line length, line count and FIFO
  status travel into frame disposition. On an incomplete camera frame,
  the writer retires accepted requests, drains the rejected frame's FIFO
  data and returns its HyperRAM slot to FREE. The display slot is kept.
- Increased the ingress FIFO from 1,024 to 2,048 words for the longer
  per-line burst at an independent PCLK. One VGA row is 320 words, so
  it can hold more than six complete lines of payload. At 48 MHz PCLK,
  one active line can arrive in 26.667 us. The 66.667 us row period
  provides drain time. Average payload is 18.432 MB/s capture plus
  36.864 MB/s replay. The 21-clock HyperRAM command guard at 48 MHz gives
  a scheduled ceiling of 73.143 MB/s before stalls. The two FIFO domains
  and four HyperRAM slots allow capture and replay to overlap.
- Applied source-synchronous I/O timing constraints. The 48 MHz capture
  budget is a design constraint; it is not presented as a sensor
  measurement. The initial implementation run exposed reset recovery and
  removal checks on the asynchronous assertion pins of two reset
  synchronizers. Constrained those assertion pins separately and kept
  timing of synchronous release and all downstream paths.


## Validation and release

- Bus-level GHDL 5.0.1 tests exercised the actual open-drain SCCB controller
  with pull-ups, ACKs, repeated START, read NACK and STOP. The configuration
  tests covered both modeled sensor row rates, real 24 MHz FPGA reference,
  retry after injected NACK and incorrect register readback, wrong chip ID,
  missing sync, and repeated periods outside the 30 fps acceptance window.
- Checked source-to-TMDS at modeled PCLKs of 24 and 48 MHz, eight full
  640×480 scans each. The 48 MHz test shifts source phase and adds HyperRAM
  response latency and occasional beat gaps. All RGB bytes, memory
  addresses, complete-frame boundaries and TMDS symbols matched. Both
  cases recorded no missed frames or FIFO faults. The strict input fault
  test discarded a truncated frame and accepted the complete next frame.
- Gowin EDA V1.9.11.03 Education synthesized, placed and routed
  GW1NSR-LV4CQN48PC6/I5 with placement 0 and routing 1. The released
  implementation has zero setup/hold violations. Worst slacks in ns were
  setup 0.472, hold 0.479,
  recovery 0.513 and removal 1.865.
  The separate DVP report covers all ten pins with setup margin
  1.936 ns and hold margin 10.980 ns under
  the stated external I/O timing budget. Vendor HyperRAM paths remain timed.
- HyperRAM wrapper SHA-256 `b737194f44db8f6cc6011df54700f76ee8508c3816d02a4a01f55ffecb55cc6d`, identical to the original
  camera and synthetic projects. Bitstream SHA-256 `894523415b24fb23ee0d784b706d690d3a00005a4e79f197a14a088310ec9738`.
- The archive includes the Gowin build, reports, programmed image and
  GHDL logs. Power, adapter levels, sensor output timing, HyperRAM
  calibration and the TV image require the physical hardware test.
