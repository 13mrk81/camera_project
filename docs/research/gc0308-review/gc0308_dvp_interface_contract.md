# DVP interface contract

## Sensor pins and sampling

| Signal | Producer and receiver contract |
|---|---|
| MCLK / clkcam | FPGA forwards clk24, nominal 24 MHz. The sensor produces a separate PCLK. Capture D[7:0], HSYNC and VSYNC together on **rising cam_pclk** in this implementation. A consumer of the registered outputs samples them on following PCLK edges while valid is high. |
| PCLK | P0:25[2] enables the pad. P0:26=03 sets [2]=0, inverted relative to the internal ISP clock named in the map. Data and HSYNC half-delay bits [7:6] are zero. P0:28=00 selects divide-by-one. [6:4]+1 is the divisor and [2:0] encodes high duration when divided. DS pp.15–16 do not guarantee a numerical DVP clock-to-output, setup or hold interval. |
| HSYNC / HREF | P0:25[1]=1, P0:26[1]=1. For the parallel RGB profile this is the high **active line-data interval**. P0:14[7]=0 restricts HSYNC to active output. P0:13 adds no tail. Each high PCLK sample within the active frame contributes exactly one byte. |
| VSYNC | P0:25[0]=1, P0:26[0]=1 selects high valid. DS p.9 illustrates the opposite V polarity. In that drawing VSYNC is high during the short Bt interval and low throughout the H-valid lines. Reversing the V polarity places lines within the long **high** interval for this profile. A VSYNC transition marks a boundary. HREF qualifies the individual bytes. Verify that HREF pulses actually lie inside this interval at the FPGA pins. |
| D[7:0] | P0:25[3]=1. Connect the identically numbered sensor and FPGA vector bits, D7 to bit 7 and D0 to bit 0. DS pp.30–31 give package pin names. The module connector and Tang Nano constraint mapping must be checked from the actual board design. |
| Blanking | P0:26[3]=0 disables horizontal-blank clock gating. Bits 5 and 4 (“allow pclk around hsync/vsync”) are clear. P1:53[7] separately controls gated OPCLK in subsampling. Treat the clock as sourced by the sensor. Count blanking time with an independent reference if clocks stop. Capture requires enough observable edges for the HREF fall and inactive frame interval. Blanking data has no pixel meaning. |

With this FPGA FSM, configuration completion crosses through two-stage synchronizers. It waits to sample VSYNC low, then a low-to-high transition. The first valid byte must arrive on a later rising edge than that transition. At least one edge with HREF low inside the frame must follow the final byte of each line, including the last line, before VSYNC falls. The start and end row margins in this profile provide those intervals in the timing model. A narrow VSYNC strobe at frame blanking, a retimed bridge, or a board-level inversion requires a trace and a fresh compatibility decision.

The 24 MHz period is 41.67 ns. Half a period at 50% duty would be 20.83 ns. This arithmetic supplies no guaranteed sampling margin. Measure D/H/V transitions relative to PCLK at the FPGA pins across the worst data transitions. Include board delay/skew, jitter and GW1NSR input setup/hold in the timing budget. Constrain the actual PCLK and input delays in the Gowin project once these bounds are known. The numerical bus setup and hold values on DS p.8 apply to SCCB only. The supplied project contains no board constraint file or DVP timing measurements.

## RGB565 packing

P0:24=A6 sets bit 7 (ISP high/low-eight selector at the baseline value), clears bit 6 (output-delay selector), sets bit 5 (average chroma), and sets bits 4:0 to 00110 (RGB565). The register map does not specify byte timing for RGB565 or quantify the upper controls in this mode. Linux maps selector 06 to `MEDIA_BUS_FMT_RGB565_2X8_BE`, and Espressif explicitly maps A6 to VGA RGB565_BE. Both support the following acquisition contract. [GalaxyCore pp.14–15 and pinned driver sources](gc0308_configuration.md#references)

| Valid sample | D7 | D6 | D5 | D4 | D3 | D2 | D1 | D0 |
|---|---|---|---|---|---|---|---|---|
| First byte A | R4 | R3 | R2 | R1 | R0 | G5 | G4 | G3 |
| Second byte B | G2 | G1 | G0 | B4 | B3 | B2 | B1 | B0 |

Form **`pixel(15 downto 0) := A & B`**. The high byte starts each active line. Begin each frame/line at phase zero, advance phase only on valid bytes, emit a pixel only after its second byte, and discard an incomplete line/frame on error. Keep address ordering separate from the numeric significance of lanes on a 32-bit bus. An example mapping is first pixel in bits 31:16, second in 15:0. A different lane convention works when the reader reverses that exact mapping.

| Geometry | Per line | Per frame |
|---|---:|---:|
| Valid DVP bytes | 1,280 | 614,400 |
| Complete RGB565 pixels | 640 | 307,200 |
| Two-pixel 32-bit words, tightly packed | 320 | 153,600 |
| Active lines | — | 480 |

`frame_byte_o` and `frame_byte_valid_o` form a registered byte stream without backpressure. Valid may stay high throughout a line. Each rising edge with valid high transfers one byte. Treating valid as a rising-edge event loses bytes. The ports expose byte/line counts but no explicit start-of-line output. A sink can reset phase at a validated frame/line boundary or use the known even 1,280-byte stride when tracking the registered stream. Only commit a frame after `frame_done_o`. A malformed frame can already have emitted a prefix before sticky `frame_error_o`. Invalidate that buffer. Any crossing to the HyperRAM or display clock needs its own coherent FIFO or handshake.

The exact same entity supports the original one-shot capture and a continuous build. The default `C_CONTINUOUS_CAPTURE=false` accepts one frame, pulses done for one PCLK, and stops until reset. Setting it true re-arms on each clean frame end. There is no ready input or buffer-ownership handshake. The sink must drain every accepted frame or implement a frame-drop policy outside this module. The width/height generics define the receiver's expected counts. The sensor ROM is specifically VGA and does not change mode when those generics change.
