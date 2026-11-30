# 0016 — 30 fps throughput and streaming feasibility

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Target clarified

The required output target is 640x480 RGB565 camera input, converted to RGB888 for HDMI, at 30 frames/s.

For the existing 640x480 RGB565 storage format:

- Pixels/frame: 640 * 480 = 307,200
- Bytes/frame: 640 * 480 * 2 = 614,400 bytes
- Frame period at 30 fps: 33.333 ms
- Average camera payload: 18.432 MB/s
- Average HyperRAM traffic for one write plus one read per frame: 36.864 MB/s, before command, turnaround, refresh and other overhead
- 32-bit words/frame: 153,600
- Average words/s in each direction: 4.608 Mword/s

The HDMI timing used by the current Sipeed 640x480 mode is 25.175 MHz pixel clock. The active pixel payload rate is 640*480*30 = 9.216 Mpixel/s; blanking and synchronization consume pixel-clock cycles but do not require frame-memory reads if the stream adapter correctly supplies pixels only during active video.

## HyperRAM bandwidth estimate

The current generated HyperRAM IP configuration is:

- W956x8MKY, x8 physical bus
- 32-bit user data width
- Burst mode 32
- MEMORY_CLK = 96 MHz
- Clock ratio described by Gowin IP as 1:2

The Gowin HyperRAM IP User Guide IPUG944-2.1E gives approximately 42% bandwidth efficiency for burst length 32. Using the x8 DDR physical data rate:

- Raw PHY bandwidth estimate = 96 MHz * 2 edges * 1 byte = 192 MB/s
- Estimated effective bandwidth at 42% = 80.64 MB/s

This is an IP-guide-level estimate, not a measurement of this exact generated IP, board routing, refresh configuration or current command scheduler. Still, it indicates that 96 MHz is not obviously insufficient for the ideal 36.864 MB/s combined read+write payload. The current 96 MHz setting should therefore not be increased solely on the basis of the 30 fps target.

Official reference:
https://cdn.gowinsemi.com.cn/IPUG944E.pdf

## Important distinction: average bandwidth vs sustained pipeline

The existing original top is a one-shot frame flow. The write FSM reaches W_DONE after a complete frame; the existing UART-era readout is started through a separate readout control path. The HDMI branch's new continuous frame reader is designed to drain sequential bursts after frame_written_i, but it has not yet been integrated with a live camera capture/write pipeline.

Consequently, the arithmetic above does NOT prove 30 fps operation. For a sustained 30 fps design, verify at least:

1. Capture FIFO never overflows while the sensor produces a continuous 30 fps stream.
2. HyperRAM write service rate is greater than the average incoming 18.432 MB/s, including burst gaps and arbitration.
3. Read service rate is greater than the HDMI active-pixel consumption rate, including read-command gaps and refresh interruptions.
4. If reads and writes overlap, the memory scheduler supports both directions and the aggregate traffic plus overhead remains below measured sustainable bandwidth.
5. Frame ownership/addressing prevents the reader from observing a frame while it is being overwritten. A frame-buffering/ping-pong policy may be required; this remains an integration-level issue, not yet implemented.
6. The output FIFO has sufficient prefill and refill margin to absorb the worst-case read latency and command turnaround.
7. The camera sensor is actually configured for 30 fps at 640x480 RGB565. The GC0308 datasheet states 30 fps VGA operation at a 24 MHz input clock; preserve the known 24 MHz camera clock unless sensor configuration is deliberately revalidated.

## Clock-resource implication

The board has two PLL resources. The current clock tree uses:
- PLL #1: 8 MHz -> 24 MHz camera/control clock.
- PLL #2: 24 MHz -> 96 MHz HyperRAM memory clock.

HDMI reference timing requires 125.875 MHz serializer clock and a /5 pixel-clock path to 25.175 MHz. The current candidate remains:
- Keep PLL #1 at 8 -> 24 MHz.
- Reconfigure PLL #2 from the 27 MHz HDMI reference to 125.875 MHz.
- Use 125.875 MHz for HDMI serialization and, only after HyperRAM IP regeneration, as the HyperRAM memory clock.
- Use CLKDIV /5 for the 25.175 MHz pixel clock.

Gowin IPUG944-2.1E lists the W956x8MKY HyperRAM operating frequency up to 200 MHz and the IP guide's parameter range includes 50–166 MHz for the relevant configuration. This makes 125.875 MHz a plausible candidate, but the installed Gowin 1.9.11.03 Education generator and the exact generated IP configuration must be checked locally. Do not feed 125.875 MHz to the current 96 MHz-generated IP.

## Current conclusion

- 30 fps is a valid and explicit project target.
- The current 96 MHz HyperRAM clock appears to have sufficient theoretical bandwidth; no increase is justified by average payload alone.
- The key unresolved risk is sustained scheduling and frame ownership, not raw memory bandwidth.
- The current branch remains not build-ready. No simulation, synthesis, P&R or board test was run for this analysis.
