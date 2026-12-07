# Verification report

**Result.** The configuration and capture RTL passed GHDL analysis, a controller-only synthesis check and 20 simulated cases. A full-size capture returned all 614,400 expected bytes in order. **No hardware measurements were available.** The optical colors, actual byte clock, measured frame rate, Gowin implementation timing and root cause on the reported board remain open.

## Static and synthesis checks

| Check | Result and boundary |
|---|---|
| Source inventory | Read the entire supplied entity and its architecture, including the configuration and capture processes. The attached RGB expansion function is the only downstream processing code provided. The actual I²C master, board constraints, HyperRAM writer/reader, HDMI chain and top-level bindings were unavailable. |
| References | Reviewed the GalaxyCore V1.0 PDF from a pinned mirror, including the p.9 waveform, plus all requested Espressif and Linux sources at pinned commits. Confirmed that the supplied ROM agrees in order and value with the 239-entry esp32-camera table after accounting for its additional 23=00 and A2→A6 format selection. |
| Audit coverage | All 240 original ROM indices and all 222 final indices occur exactly once in the comparison. Checked the page selectors, register order, and all 28 post-initialization read fields against the VHDL tables or final format check. The audit identifies map omissions, conflicting access types and defaults that cannot be reconstructed. |
| Interface | Compared the original and final entity and master-component declarations byte for byte. Same generics, port directions, widths and order. The testbench binds a model only inside its own simulation library. |
| Counts | Init index range 0–222, displayed in 8 bits. Masked verification index 0–27, displayed in 5 bits. The sentinel values fit. At VGA, 11 byte-count bits hold 1,280 and 10 line-count bits hold 480. End checks prevent overrange increments. The 16-bit diagnostic frame counter wraps after 65,536 starts. |
| Delays and handshakes | At defaults, POR count 24,000, each settling count 1,920,000 and bus watchdog count 2,400,000. Minima require 15, 21 and 22 bits respectively. State transitions add clock-edge overhead. Start strobes are single-cycle and the controller waits for done before another request. A stalled transaction ends in sticky error. The real master must satisfy the contract. |
| Tools | GHDL 5.0.1 (Debian mcode). RTL analyzed as VHDL-93. GHDL synthesized the configuration/capture top with default hardware generics and inferred ROM logic. It reported the external master as unbound and ignored Gowin-specific syn_keep attributes. Board synthesis, fit, pin assignment, GAO retention and static timing closure require the Gowin project. |
| Sampling and CDC | Reviewed the rising-edge capture and blanking margins against p.9 with 26=03. Simulated independent PCLK and configuration clocks, synchronous release of PCLK reset, and reset while PCLK stopped. A done signal can arrive before the pass/fail crossing. Capture waits for an asserted verdict. Analog metastability and I/O timing cannot be certified by the RTL model. |
| Color | Reviewed numeric RGB565 layout against the two independent big-endian drivers. Simulated the exact user-supplied expansion for all 65,536 words, checking each output against an integer channel/bit-replication model. No pin trace, HyperRAM dump or HDMI capture was supplied. |

## Simulation

Run `sh sim/run.sh` from the package with GHDL and Python 3 on PATH. The optional GHDL environment variable accepts an absolute executable path. The runner uses a temporary work directory, analyzes the production source as VHDL-93, then uses VHDL-2008 for the bench. It creates temporary builds for the two optional profiles. To repeat the controller-only synthesis check, analyze the RTL alone in an empty library and run `ghdl --synth --std=93 camera_interface > netlist.vhd`.

The model accepts the **component transaction interface**, inserts variable two-to-four-cycle completion latency, checks every direction/address/write byte against a fixed golden sequence, implements two banks, and deliberately leaves an unexpected bank after reset. It models the chip ID and frame-suppression reset field. Reserved bits can read differently from their write values. It checks recovery/settling gaps with accelerated clock-count generics. The normal sequence comprises 255 transactions, including 3 pre-table transactions, 222 ROM writes, 2 verification bank selectors, 27 masked reads and 1 final format read. Neither the wire protocol nor the physical sensor is simulated.

| Case(s) | Stimulus | Observed result |
|---|---|---|
| 0 | All acknowledgments, full VGA, changing byte on every sample, second-frame attempt | Exact 1,280 bytes per line and 480 lines, correct registered byte and counts throughout, one done pulse, next frame suppressed. Reserved 23[7] and 25[7:4] did not fail verification. |
| 1–4 | Initial selector NACK, ID read NACK, wrong ID, reset NACK | Sticky configuration failure, capture error and respective GAO reason 1–4. |
| 5–7 | NACK on P1:30 init write, NACK on P0:23 read, inverted-color bit forced high | GAO recorded correct bank/address, mask and WAIT state for each. In case 7, actual 81, expected 00, mask 07, reason 7. |
| 8–11 | Final format NACK, final format A2, verify-bank selector NACK, no done on effects read | Codes 8, 9, A, B respectively. Final read reported A2 against A6/FF. A timeout left actual-valid low. |
| 12–15 | Short line, long line, missing line, extra line | Each malformed stream raised capture error. No successful frame completion was accepted. Small rasters kept these failure locations easy to inspect. |
| 16 | P1:54 returns 22 | Page 1, expected 11, actual 22, mask FF, reason 7. |
| 17 | Complete one-shot capture, stop PCLK, reset/reconfigure, resume PCLK | A second complete frame was accepted after restart. |
| 18 | Continuous build, two successive valid frames | Both frames passed with a separate one-cycle done pulse. |
| 19 | Diagnostic build with P0:2E=01 | The model observed and verified the selected value. One-shot capture passed. The bench supplies its own DVP data and does not model the sensor's pattern generator. |

For cases 1–11 and 16 the runner also parses the VCD and compares the frozen diagnostic context with independently specified values. The checks cover terminal state, reason, failing transaction state, page validity, address, expected data, mask and actual-data validity. Returned bytes are checked when valid.

## Reading a failure in Gowin GAO

Clock the configuration analyzer from clk24. Trigger on `config_fail_sig`, `config_done_sig` or the first assertion of `nack_seen_sig`. The current state will eventually read ST_ERROR (ordinal 16). Read `transaction_state_dbg` for the WAIT state of the actual failed request. `verify_page_sig` is the last acknowledged bank before that request when `verify_page_known_sig=1`. The initial selector and the first selector after reset can legitimately have unknown incoming bank. For selector failures, `verify_expect_sig[0]` also identifies the requested destination.

| Probe | Interpretation |
|---|---|
| verify_addr_sig / verify_expect_sig / verify_mask_sig | Failed address, expected read value or attempted write byte, mask. Writes use 00 because their bus ACK supplies the result. |
| last_readback_sig / readback_valid_sig | Use actual byte only when valid=1. On a write, NACK or timeout the data latch can still hold an older successful read. |
| i2c_rw_sig / chip_id_sig / rgb565_readback_sig / rgb565_confirm_sig | Direction and dedicated ID/format observations. The latter confirmation is required for pass. |
| init_index_dbg / verify_index_dbg / cfg_state_dbg / transaction_state_dbg | Zero-based ROM/list position, current state and last bus wait. The verify-page wait is state 17. |
| error_code_sig | 0 clear, 1 initial page NACK, 2 ID NACK, 3 wrong ID, 4 reset NACK, 5 init-write NACK, 6 verify-read NACK, 7 masked mismatch, 8 format-read NACK, 9 format mismatch, A verify-page NACK, B no-done timeout, F unexpected state. |

## Hardware acceptance procedure

1. **Identify the device.** Record the board, camera module, RTL build, pin constraint revision and illumination. Measure the forwarded 24 MHz MCLK, physical RESETB and PWDN. Decode SCCB including the final master NACK on reads. Require P0:00=9B before reset and again during verification.
2. **Confirm configuration.** Observe FE=80, recovery delay, first FE=00, writes to both banks and the verification selectors. Capture config_done/pass and the final A6 read. If verification fails, record the GAO context above before resetting. Check optical/diagnostic build selection against P0:2E.
3. **Observe DVP timing.** Use a PCLK-domain GAO for H/V/data and a scope or independent reference clock for timing. Record PCLK frequency, duty cycle, H/V active levels, data transitions relative to rising edges, line spacing and VSYNC period for several frames. Check setup/hold margin from board and FPGA timing data. Repeat in bright and dim light to expose AEC-dependent frame extension.
4. **Count the stream.** Count exactly 1,280 HREF-high rising samples per line and 480 lines per frame, 614,400 accepted bytes total. Trigger on line end to inspect last_line_bytes_sig and line_count_sig. Confirm the final HREF fall is sampled before VSYNC ends. Require frame_done_o and a clear frame_error_o. In a continuous build verify multiple frame completions, memory throughput and buffer ownership.
5. **Establish phase and ordering.** Select the internal test image and record a line at the pins and packer. Observe the first two valid bytes and their 16-bit concatenation at multiple transitions. Record the corresponding adjacent pair in a 32-bit HyperRAM word and the halfwords read for display. Exercise the exact mixed-word stimuli in the color diagnostic with a known digital source.
6. **Check optical black, white and primaries.** Return 2E to 00 and reset. Capture covered-lens/black, diffuse white or gray, and saturated red, green and blue patches once exposure and white balance settle. Check increasing luminance and dominant channels both before memory and at RGB888. An optical black/white patch need not reach digital 0000/FFFF. Check those exact endpoints with digital injection.
7. **Validate the display and normal scene.** Display known-color HDMI bars independent of the camera, then a color chart and a natural scene. Compare stored RGB565 pixels with pre-TMDS RGB888 samples. Record a trace on each side of the first divergent stage and keep the original and corrected images for comparison.

**Open evidence.** The specific production module's gamma-bank access and P0:AB reset value, exact test image, MCLK-to-row-clock relationship, output edge margin and measured frame rate require hardware observation. The report of recognizable imagery is valuable history. It does not identify which hardware revision, build or layer produced the color fault. Gowin synthesis and board validation have not been performed.
