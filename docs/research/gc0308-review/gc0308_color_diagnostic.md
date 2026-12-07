# Diagnosing the negative-looking image

The supplied ROM already writes P0:23=00 and P0:24=A6. A scene with recognizable geometry and strange colors is consistent with several failures, including correct timing with incorrect byte interpretation. Record a trace on the failing **original** build if available. Compare the same scene and illumination after the changes. Changing firmware before recording the failing signal can hide which layer produced it.

## Known values and the expansion function

The supplied function is correct when its 16-bit input is RRRRRGGG GGGBBBBB. It takes bits 15:11, 10:5 and 4:0, then fills the low output bits with the high bits of each component. This is monotonic. For example, 001F expands to blue 0000FF and F800 to red FF0000. It has no arithmetic or logical operation that inverts brightness. The simulation also checked the supplied function over all 65,536 inputs.

| Digital stimulus | First DVP byte | Second byte | Packed pixel | Expanded RRGGBB |
|---|---|---|---|---|
| Black | 00 | 00 | 0000 | 000000 |
| White | FF | FF | FFFF | FFFFFF |
| Red | F8 | 00 | F800 | FF0000 |
| Green | 07 | E0 | 07E0 | 00FF00 |
| Blue | 00 | 1F | 001F | 0000FF |
| Mixed A | 12 | 34 | 1234 | 1045A5 |
| Mixed B | AB | CD | ABCD | AD796B |

These are exact digital vectors suitable for a bench, debug data source or memory fixture. An optical color card is useful for dominant-channel tests. Illumination, AWB, exposure, black-level correction and gamma affect its actual codes. Black and white alone cannot reveal a byte swap or an exchange of R and B.

## Locate the first divergent value

1. Read the actual sensor settings. Check the masked P0:23 result, P0:24=A6, P0:2E diagnostic bits and config pass. If 23[0] is set, the sensor is commanded to invert color. If 23[1] is set, inspect BA/BB fixed chroma. Bit 2 selects edge map. A desired byte in the write ROM is weaker evidence than the same value read back.
2. Trigger GAO on a new line and capture D[7:0], HREF, VSYNC, registered byte, byte valid and packed pixel. Compare the first two pairs with both the physical pins and the packer output. Use two different neighboring colors or a transition across a vertical edge. A constant field hides phase errors.
3. Compare two packed pixels at the HyperRAM write interface with the same address at readback and the two halfwords as consumed. At the HDMI input, compare the pre-TMDS R, G and B buses with the expansion table. A synthetic pattern injected at each available boundary makes the first difference observable without changing the product color transform.

## Failure mechanisms

| Mechanism | Expected signature | Discriminating test |
|---|---|---|
| Sensor negative effect | Bright and dark regions exchange sense already in reconstructed DVP data. ISP inversion may differ from a perfect post-RGB bitwise complement. | Read P0:23 with mask 07 and inspect a dark-to-light ramp at the pins. If bit 0 is set, compare after writing normal mode and reading it back. |
| Incorrect sensor format | YUV422 still yields two bytes per pixel on average, with plausible geometry but strong false color and alternating chroma. A single-component format can change line byte count. | Read the entire 24 byte, particularly bits 4:0, then compare four consecutive bytes across color patches. YUV Y/Cb/Cr cadence differs from two stable RGB565 bytes. |
| RGB/BGR exchange | Pure red and blue trade places. Green, gray, white and black are preserved. | Apply F800, 07E0 and 001F at the packer output and inspect numeric RGB before HDMI. Then compare a chart at the camera input. |
| Two bytes reversed within each pixel | Strong hue errors across a flat color. Black and white remain correct. For red F8 00 the incorrectly assembled word is 00F8. | At one active line compare each observed A,B to A&B at the packer. Byte-swapped red/green/blue become 00F8/E007/1F00. |
| One-byte alignment slip | Pairs combine the low byte of one pixel with the high byte of its neighbor. A flat patch may resemble a simple swap. Colored fringes or shifted transitions expose it. | Capture the first six valid bytes of two lines containing adjacent distinct pixels. Check phase reset and valid gating. Sequence 12 34 AB CD must yield 1234,ABCD. |
| DVP data-bit inversion | Inverting all eight wires yields the exact bitwise complement of each 565 word. Black/white reverse and red becomes cyan. One inverted bit produces a fixed XOR discrepancy and intensity steps. | Compare the same byte on the physical bus and at the FPGA input. XOR corresponding samples across many values and check for constant FF or a recurring single-bit mask. |
| DVP pin-order mismatch | Gray ramps can zigzag or posterize. Channels have incorrect weights. Black and white can stay correct. | Compare package/connector labels with the Gowin pin constraints. Use a known digital sequence with isolated bits, or correlate each individual physical line with the sampled vector over a varied captured sequence. |
| Incorrect PCLK sampling edge or skew | Sparkles, unstable bit combinations or repeatable corruption at transitions. Static scenes sometimes look stable. | Scope PCLK, HREF and representative low/high data pins at the FPGA. Compare multiple captures of a fixed sensor test image. Check setup/hold and clock constraints before changing edge or delay bits. |
| Incorrect 32-bit memory write packing | Adjacent pixels exchange positions, byte lanes mix, or the defect repeats every two pixels. | Write known adjacent words 1234 and ABCD through the normal packer. Record the 32-bit write data, address, byte strobes and expected chronological lanes. |
| Incorrect 16-bit extraction on read | HyperRAM data can be correct while odd/even pixels swap, repeat or use different byte ordering. | Inject one known 32-bit word. Observe read response, halfword select, pixel-valid timing and both 16-bit pixels just ahead of expansion. |
| Incorrect HDMI RGB channel mapping | Stable, accurately timed image with a consistent permutation of primary colors, including under synthetic HDMI-only stimulation. | Present red, green and blue in order at the HDMI input. Trace each bus into the encoder and check output under active video. For conventional HDMI RGB, channels 2/1/0 carry R/G/B respectively. |
| TMDS lane or differential polarity error | A data-lane exchange can permute colors. A control/clock-lane error or pair polarity error can disrupt lock, blanking or decoding. A uniform negative is an unreliable signature. | Use a known pre-TMDS color-bar frame with the camera bypassed. Verify encoder channels, control periods, serializer mapping, differential P/N constraints and sink lock. Compare digital decoder/analyzer output if available. |
| ISP tone, hue, saturation or automatic controls | Gamma/contrast can crush shadows or highlights. Fixed chroma or missing AWB can give grayscale or a cast. These mechanisms can leave geometry intact. | Compare test image and optical gray ramp, observe live AWB gains and Y average after settling, and check 20/21/22/D2 and the luma curve. With normal mode selected, inspect 2E[3] for skin map and 21[2] for auto-gray. |

## Internal diagnostic profile

Set `C_DEBUG_MODE2` in the configuration architecture to `x"01"`, rebuild and reset. The same constant programs P0:2E and supplies its masked verification value. Keep P0:23=00 and P0:24=A6. Record the stable pattern at the sensor pins and compare it with the displayed frame. Restore `x"00"` and reset for optical tests. DS pp.16–17 describe two test-image bits. Linux and Espressif expose corresponding controls, with differing pattern labels. The register map gives no exact bar colors, order or insertion point in the ISP. Use synthetic digital vectors for bit-exact pipeline verification. [Reference versions](gc0308_configuration.md#references)
