# GC0308 register audit

The original ROM issues 240 writes, including four page selectors. The revised ROM issues 222. Both use zero-based indices. Each original index occurs once below. The two tables also include newly programmed registers, read-only checks, and the out-of-table reset and verification selectors.

## Reading the comparison

All register numbers, data and masks are hexadecimal. Defaults come from the GalaxyCore V1.0 register list, with paired fields combined only when the bit positions are clear. A dash means no value was published or no write is made, as indicated by the column. “Reset” in the new-value column selects the sensor's post-reset behavior. S denotes the pinned Espressif settings, L the pinned Linux driver. Source links and revision identifiers are in [the configuration notes](gc0308_configuration.md#references).

The class column uses M mandatory configuration, O operating-mode configuration, Q image-quality configuration, P optional configuration, D dynamic or automatically controlled, U reserved or undocumented, R redundant, X incorrectly configured and I insufficient evidence. Readback **gate** compares the stated mask. **sample** means a documented readable setting, omitted from the boot gate. **live** yields a sample whose value may move. **?** means readback semantics are uncertain. A zero mask always means no boot comparison. Confidence H indicates published semantics, M a material qualification and L undocumented behavior or a source conflict. Confidence indicates the strength of the register interpretation. Physical validation is pending.

Field ranges identify implemented or described bits. Unlisted bits have no assigned use here. Where a datasheet row spans two bytes or multiple subfields, the name is expanded for readability. Blank access cells within a clearly shared high/low field inherit the paired field's access. Individual blank/contradictory access cells are qualified separately. No reset byte is inferred from a driver's programmed value.

## Register comparison

| Page | Address | Register | Default | Previous value | New value | Verification mask | Justification | Reference | Confidence | Old → new ROM index | Access / readback | Class | Fields and function |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | 00 | Chip_ID | 9B | — | read only | FF | Identify the sensor before reset and again on page 0. | DS 10–11 | H | — → — | RO / gate | M | 7:0 silicon identifier, expected 9B |
| 0 | 01 | Hb low | 6A | 32 | 32 | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 226 → 208 | RW / gate | O | 7:0 horizontal blanking low byte, high nibble in 0F |
| 0 | 02 | Vb low | 70 | 0C | 0C | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 227 → 209 | RW / gate | O | 7:0 vertical blanking low byte, high nibble in 0F |
| 0 | 05 | Rowstart high | 00 | 00 | 00 | 01 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 2 → 2 | RW / gate | O | 0 row start bit 8 |
| 0 | 06 | Rowstart low | 00 | 00 | 00 | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 3 → 3 | RW / gate | O | 7:0 row start |
| 0 | 07 | Column start high | 00 | 00 | 00 | 03 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 4 → 4 | RW / gate | O | 1:0 column start bits 9:8 |
| 0 | 08 | Column start low | 00 | 00 | 00 | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 5 → 5 | RW / gate | O | 7:0 column start |
| 0 | 09 | Window height high | 01 | 01 | 01 | 01 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 6 → 6 | RW / gate | O | 0 height bit 8 |
| 0 | 0A | Window height low | E8 | E8 | E8 | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 7 → 7 | RW / gate | O | 7:0 height |
| 0 | 0B | Window width high | 02 | 02 | 02 | 03 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 8 → 8 | RW / gate | O | 1:0 width bits 9:8 |
| 0 | 0C | Window width low | 88 | 88 | 88 | FF | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 9 → 9 | RW / gate | O | 7:0 width |
| 0 | 0D | vs_st | 02 | 02 | 02 | 00 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 10 → 10 | RW / sample | O | 7:0 start interval in rows |
| 0 | 0E | vs_et | 04 | 02 | 02 | 00 | Set the array origin, raster or blanking used in the p.9 frame equation. | DS 10–11 | H | 11 → 11 | RW / sample | O | 7:0 end interval in rows, require VB > St + Et |
| 0 | 0F | Vb / Hb high | 00 | 01 | 01 | FF | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 228 → 210 | RW / gate | O | 7:4 VB high, 3:0 HB high |
| 0 | 10 | Rsh_width | 22 | 26 | 26 | 00 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 12 → 12 | RW / sample | O | 7:4 reset-gate width ×2, 3:0 sample/hold width ×2 |
| 0 | 11 | Tsp_width | 0D | 0D | 0D | 00 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 13 → 13 | RW / sample | O | 7:2 transfer width, 1:0 spacing ×2 |
| 0 | 12 | Sh_delay | 42 | 2A | 2A | FF | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 14 → 14 | RW / gate | O | 7:0 post-row sample/hold delay in row-time formula |
| 0 | 13 | Row_tail_width | 00 | 00 | 00 | 00 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 15 → 15 | RW / sample | O | 3:0 extra HSYNC tail width |
| 0 | 14 | CISCTL_Mode1 | 00 | 10 | 10 | B3 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 16 → 16 | RW / gate | O | 7 continuous HSYNC, 5:4 CFA sequence, 1 flip, 0 mirror |
| 0 | 15 | CISCTL_mode2 | 0A | 0A | 0A | C3 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 17 → 17 | RW / gate | O | 7:6 output size (00 VGA), 5:2 reserved, 1 new exposure, 0 bad-frame suppression |
| 0 | 16 | CISCTL_mode3 | 05 | 05 | 05 | 00 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 18 → 18 | RW / sample | O | 4 internal ADC capture edge, 3:0 ADC pipe stages |
| 0 | 17 | CISCTL_mode4 | 05 | 01 | 01 | 00 | Retain the row sequencer and analog sampling profile used with the full window. | DS 11 | H | 19 → 19 | RW / sample | O | 5:3 reserved, 2 black-sun correction, 1:0 black-sun control |
| 0 | 18 | NA | — | 44 | 44 | 00 | Keep the established ordered write found in both S and L. | DS 11 / S,L | L | 20 → 20 | RW (NA) / ? | U | Map says NA, no bit meanings |
| 0 | 19 | NA | — | 44 | 44 | 00 | Keep the established ordered write found in both S and L. | DS 11 / S,L | L | 21 → 21 | RW (NA) / ? | U | Map says NA, no bit meanings |
| 0 | 1A | Analog mode 1 | 17 | 2A | 2A | 00 | Retain the powered analog and pad profile for this 24 MHz board. | DS 11–13 | H | 22 → 22 | RW / sample | O | 7,6 reserved, 5:4 column current, 3:2 common voltage control, 1 clock delay, 0 analog power-down |
| 0 | 1B | Analog mode 2 | 00 | 00 | 00 | 00 | Keep the zero reserved value used by S and L. | DS 11–13 | L | 23 → 23 | RW / ? | U | 7:2 and 1:0 reserved |
| 0 | 1C | Hrst_rsg_v18 / Da_rsg / Txhigh_en / Da18_r | 41 | 49 | 49 | 00 | Retain the powered analog and pad profile for this 24 MHz board. | DS 11–13 | H | 24 → 24 | RW / sample | O | 7 hard reset, 6:4 row-select voltage, 3 TX high, 1:0 internal D18 |
| 0 | 1D | Vref_v25 | BA | 9A | 9A | 00 | Retain the powered analog and pad profile for this 24 MHz board. | DS 11–13 | H | 25 → 25 | RW / sample | O | 7 internal Vref enable, 6:4 Vref, 3 internal DA25 enable, 1:0 DA25 voltage |
| 0 | 1E | ADC_R | 11 | 61 | 61 | 00 | Retain the powered analog and pad profile for this 24 MHz board. | DS 11–13 | H | 26 → 26 | RW / sample | O | 7 reserved, 6:5 amplifier current, 1:0 sref |
| 0 | 1F | PAD_drv | 15 | 00 | 00 | 00 | Retain the powered analog and pad profile for this 24 MHz board. | DS 11–13 | H | 27 → 27 | RW / sample | O | 5:4 sync drive, 3:2 data drive, 1:0 PCLK drive |
| 0 | 20 | Block_enable_1 | FF | 7F | 7F | FF | Establish the selected ISP or DVP mode. | DS 14–16 | H | 28 → 28 | RW / gate | O | 7 BKS, 6 RGB gamma, 5 CC, 4 edge, 3 interpolation, 2 denoise, 1 defect removal, 0 LSC |
| 0 | 21 | Block_enable_2 | FF | FA | FA | 7F | Establish the selected ISP or DVP mode. | DS 14–16 | H | 29 → 29 | RW / gate | O | 6 blue edge, 5 skin, 4 chroma hue, 3 Y stretch, 2 auto-gray, 1 luma gamma, 0 HSP |
| 0 | 22 | AAAA_enable | 40 | 57 | 57 | 76 | Keep AWB/ABS/auto saturation/DNDD. Read only DS-defined bits. | DS 14–16 | H | 30 → 30 | RW / gate | O | 6 auto DNDD, 5 auto EE, 4 auto saturation, 2 ABS, 1 AWB. 7,3,0 NA |
| 0 | 23 | special_effect | 00 | 00 | 00 | 07 | Move before RGB output enable. Clear and verify all three effects. | DS 14–16 | H | 133 → 31 | RW / gate | O | 2 edge map, 1 fixed CbCr, 0 inverse color. 7:3 NA |
| 0 | 24 | Output_format | A2 | A6 | A6 | FF | Keep high-byte-first RGB565 and original upper controls. Final dedicated check. | DS 14–16 / DVP,L | H | 31 → 32 | RW / gate | O | 7 ISP high/low eight, 6 output delay, 5 average chroma, 4:0 data mode = 06 RGB565 |
| 0 | 25 | output_en | 00 | 0F | 0F | 0F | Enable all four DVP outputs. Check only defined bits. | DS 14–16 | H | 32 → 33 | RW / gate | O | 3 data, 2 PCLK, 1 HSYNC, 0 VSYNC pad enables |
| 0 | 26 | sync_mode | 3F | 03 | 03 | FF | Keep the existing H/V, edge and blanking timing. | DS 14–16 | H | 33 → 34 | RW / gate | O | 7 data half delay, 6 HSYNC half delay, 5/4 allow PCLK around H/V sync, 3 gate in HB, 2 clock polarity, 1 H polarity, 0 V polarity |
| 0 | 28 | clk_div_mode | 00 | 00 | 00 | 77 | Retain divide-by-one setting. Ignore undefined bits 7 and 3. | DS 14–16 | H | 34 → 35 | RW / gate | O | 6:4 divider minus one, 2:0 high duration after division |
| 0 | 2D | Debug_mode1 | 08 | 0A | 0A | 00 | Establish the selected ISP or DVP mode. | DS 16–17 | H | 35 → 36 | RW / sample | O | 3:2 pipe gate mode, 1 AWB gain mode, 0 more boundary mode |
| 0 | 2E | Debug_mode2 | 00 | — | 00 | 0B | Explicitly disable internal test images and skin map in the optical build. | DS 16–17 | H | — → 37 | RW / gate | O | 5 reserved, 3 skin map, 1 test image type 1, 0 test image type 2 |
| 0 | 2F | Debug_mode3 | 01 | 01 | 01 | 00 | Establish the selected ISP or DVP mode. | DS 16–17 | H | 36 → 38 | RW / sample | O | 0 update gain mode |
| 0 | 30 | Blk_mode | 24 | F7 | F7 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 37 → 40 | RW / sample | Q | 7 dark-current mode, 6:4 smoothing, 3:2 row selection, 1 measure dark current, 0 offset enable |
| 0 | 31 | Blk_limit_value | 40 | 50 | 50 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 38 → 41 | RW / sample | Q | 6:0 limit |
| 0 | 32 | Global_offset | 01 | 00 | 00 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 39 → 42 | RW / sample | Q | 6:0 offset ×2 |
| 0 | 33 | Current_R_offset | — | 28 | reset | 00 | Omit the write to a current offset labeled RO. Monitor its live value when diagnosing BLK. | DS 17–18 / S,L | M | 40 → — | RO / live | D | 6:0 current red offset (width column says six) |
| 0 | 34 | Current_G_offset | — | 2A | reset | 00 | Omit the write to a current offset labeled RO. Monitor its live value when diagnosing BLK. | DS 17–18 / S,L | M | 41 → — | RO / live | D | 6:0 current green offset (width column says six) |
| 0 | 35 | Current_B_offset | — | 28 | reset | 00 | Omit the write to a current offset labeled RO. Monitor its live value when diagnosing BLK. | DS 17–18 / S,L | M | 42 → — | RO / live | D | 6:0 current blue offset (width column says six) |
| 0 | 39 | Exp_rate_darkc | 04 | 04 | 04 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 43 → 43 | RW / sample | Q | 8-bit dark-current exposure rate |
| 0 | 3A | offset_submode / offset_ratio | 20 | 20 | 20 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 44 → 44 | RW / sample | Q | 7:6 mode, 5:0 offset ratio Q1.5 |
| 0 | 3B | darkc_submode / dark_current_ratio | 10 | 20 | 20 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 17–18 | H | 45 → 45 | RW / sample | Q | 7:6 mode, 5:0 dark-current ratio Q1.5 |
| 0 | 3C | Manual_G1_offset | 02 | 00 | 00 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 18 | H | 46 → 46 | RW / sample | Q | 5:0 signed S5 manual offset |
| 0 | 3D | Manual_R1_offset | 3E | 00 | 00 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 18 | H | 47 → 47 | RW / sample | Q | 5:0 signed S5 manual offset |
| 0 | 3E | Manual_B2_offset | 3F | 00 | 00 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 18 | H | 48 → 48 | RW / sample | Q | 5:0 signed S5 manual offset |
| 0 | 3F | Manual_G2_offset | 03 | 00 | 00 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 18 | H | 49 → 49 | RW / sample | Q | 5:0 signed S5 manual offset |
| 0 | 46 | Crop_win_mode | 00 | — | 00 | 80 | Explicitly disable output crop for the 648 × 488 processing window. | DS 16–17 | H | — → 39 | RW / gate | O | 7 crop enable, 5:4 Y start high, 2:0 X start high |
| 0 | 50 | Global_gain | 12 | 14 | 14 | 00 | Preserve sensor channel gain calibration ahead of color processing. | DS 18 | H | 50 → 50 | RW / sample | Q | 5:0 Q2.4, 10 = unity |
| 0 | 52 | Auto_postgain | 40 | 41 | reset | 00 | Omit the postgain seed. Its steady-state owner is AEC, and the map labels it RO. | DS 18 / S,L | M | 51 → — | RO / manual* / live | D | 7:0 AEC-owned postgain, manual control mentioned when AEC off |
| 0 | 53 | Channel_gain_G1 | 80 | 80 | 80 | 00 | Preserve sensor channel gain calibration ahead of color processing. | DS 18 | H | 52 → 51 | RW / sample | Q | 7:0 Q1.7 channel pre-gain |
| 0 | 54 | Channel_gain_R | 80 | 80 | 80 | 00 | Preserve sensor channel gain calibration ahead of color processing. | DS 18 | H | 53 → 52 | RW / sample | Q | 7:0 Q1.7 channel pre-gain |
| 0 | 55 | Channel_gain_B | 80 | 80 | 80 | 00 | Preserve sensor channel gain calibration ahead of color processing. | DS 18 | H | 54 → 53 | RW / sample | Q | 7:0 Q1.7 channel pre-gain |
| 0 | 56 | Channel_gain_G2 | 80 | 80 | 80 | 00 | Preserve sensor channel gain calibration ahead of color processing. | DS 18 | H | 55 → 54 | RW / sample | Q | 7:0 Q1.7 channel pre-gain |
| 0 | 5A | AWB_R_gain | 50 | 56 | 56 | 00 | Retain the AWB starting gain. The loop may change it after programming. | DS 18 | H | 56 → 55 | RW / live | D | 7:0 Q2.6 current red white-balance gain |
| 0 | 5B | AWB_G_gain | 40 | 40 | 40 | 00 | Retain the AWB starting gain. The loop may change it after programming. | DS 18 | H | 57 → 56 | RW / live | D | 7:0 Q2.6 current green white-balance gain |
| 0 | 5C | AWB_B_gain | 48 | 4A | 4A | 00 | Retain the AWB starting gain. The loop may change it after programming. | DS 18 | H | 58 → 57 | RW / live | D | 7:0 Q2.6 current blue white-balance gain |
| 0 | 5D | Lsc_decrease_level1 | 12 | 12 | 12 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 18–19 | H | 67 → 66 | RW / sample | Q | 5:0 Q4.2 lens-shading roll-off gain |
| 0 | 5E | Lsc_decrease_level2 | 1A | 1A | 1A | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 18–19 | H | 68 → 67 | RW / sample | Q | 5:0 Q4.2 lens-shading roll-off gain |
| 0 | 5F | Lsc_decrease_level3 | 24 | 24 | 24 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 18–19 | H | 69 → 68 | RW / sample | Q | 5:0 Q4.2 lens-shading roll-off gain |
| 0 | 60 | DN_mode_en | 07 | 07 | 07 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 70 → 69 | RW / sample | Q | 4 zero weight, 3 share, 2 adaptive center weight, 1 LSC denoise, 0 B mode |
| 0 | 61 | DN_mode_ratio | 22 | 15 | 15 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 71 → 70 | RW / sample | Q | 5:4 center adaptive ratio, 3:2 LSC ratio, 1:0 B-mode ratio |
| 0 | 62 | DN_bilat_b_base | 0C | 08 | 08 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 72 → 71 | RW / sample | Q | 5:0 fixed bilateral B |
| 0 | 64 | DN_bilat_n_base / DN_C_weight | 05 | 03 | 03 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 73 → 72 | RW / sample | Q | 7:4 base noise, 3:0 center pixel weight |
| 0 | 66 | DD_dark_bright_TH | E (field*) | E8 | E8 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | M | 74 → 73 | RW / live | D | 7:4 dark, 3:0 bright threshold (ASDE/user). Only one nibble default printed |
| 0 | 67 | DD_flat_TH | 86 | 86 | 86 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 75 → 74 | RW / sample | Q | 7:0 flatness threshold |
| 0 | 68 | DD_limit / DD_ratio | 82 | 82 | 82 | 00 | Keep Bayer noise/defect parameters with 20[2:1] and automatic DNDD. | DS 20–21 | H | 76 → 75 | RW / sample | Q | 7:4 defect threshold, 1:0 brightness difference ratio |
| 0 | 69 | ASDE gain high threshold | 20 | 18 | 18 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 77 → 76 | RW / sample | Q | 7:0 Q4.4 high-gain threshold |
| 0 | 6A | ASDE_DN_c_slope / gain_mode | AF | 0F | 0F | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 78 → 77 | RW / sample | Q | 7:4 Q1.3 center slope, 3 postgain, 2 pregain, 1 global gain, 0 NA |
| 0 | 6B | ASDE_DN_b_slope / DN_n_slope | AA | 00 | 00 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 79 → 78 | RW / sample | Q | 7:4 B slope, 3:0 N slope |
| 0 | 6C | ASDE_DD_bright_th_start / slope | 5F | 5F | 5F | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 80 → 79 | RW / sample | Q | 7:4 bright threshold start, 3:0 slope |
| 0 | 6D | ASDE_DD_limit_start / slope | 8F | 8F | 8F | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 81 → 80 | RW / sample | Q | 7:4 limit start, 3:0 slope |
| 0 | 6E | ASDE_auto_EE1_effect_start / slope | 58 | 55 | 55 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 82 → 81 | RW / sample | Q | 7:4 edge 1 start, 3:0 slope |
| 0 | 6F | ASDE_auto_EE2_effect_start / slope | 48 | 38 | 38 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 83 → 82 | RW / sample | Q | 7:4 edge 2 start, 3:0 slope |
| 0 | 70 | ASDE_auto_saturation_dec_slope | 10 | 15 | 15 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 84 → 83 | RW / sample | Q | 7:0 automatic saturation decrease slope |
| 0 | 71 | ASDE_auto_saturation_low_limit / sub_slope | 31 | 33 | 33 | 00 | Retain the gain-dependent DN, defect, saturation or edge response with 22. | DS 19–20 | H | 85 → 84 | RW / sample | Q | 7:4 saturation floor, 3:0 subtraction slope |
| 0 | 72 | EEINTP mode 1 | EC | DC | DC | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 86 → 85 | RW / sample | Q | 7 edge add 1, 6 HP3, 5 edge 2, 4 high-pass, 3 LP interpolation, 2 LP edge, 1:0 LP mode |
| 0 | 73 | EEINTP mode 2 | 80 | 00 | 00 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 87 → 86 | RW / sample | Q | 7 edge add 2, 5 direction, 4 fixed direction threshold, 3:0 reserved |
| 0 | 74 | Direction TH1 | 05 | 02 | 02 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 88 → 87 | RW / sample | Q | 5:0 lower direction criterion |
| 0 | 75 | Direction TH2 | 3F | 3F | 3F | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 89 → 88 | RW / sample | Q | 5:0 upper direction criterion |
| 0 | 76 | Diff_HV_TI_TH / Direction diff TH | 50 | 02 | 02 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 90 → 89 | RW / sample | Q | 7:4 HV/TI threshold, 3:0 direction difference |
| 0 | 77 | Edge1 effect / Edge2 effect | 84 | 38 | 38 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 91 → 90 | RW / live | D | 7:4 edge 1, 3:0 edge 2, user or ASDE |
| 0 | 78 | Edge_pos_ratio / Edge_neg_ratio | 88 | 88 | 88 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 92 → 91 | RW / sample | Q | 7:4 positive and 3:0 negative ratios, Q1.3 |
| 0 | 79 | Edge1_max / Edge1_min | 61 | 81 | 81 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 93 → 92 | RW / sample | Q | 7:4 maximum, 3:0 minimum |
| 0 | 7A | Edge2_max / Edge2_min | 61 | 81 | 81 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 94 → 93 | RW / sample | Q | 7:4 maximum, 3:0 minimum |
| 0 | 7B | Edge1_th / Edge2_th | 22 | 22 | 22 | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 95 → 94 | RW / sample | Q | 7:4 edge 1 and 3:0 edge 2 thresholds |
| 0 | 7C | Edge_pos_max / Edge_neg_max | F8 | FF | FF | 00 | Preserve interpolation and edge response with 20[4:3]. | DS 21 | H | 96 → 95 | RW / sample | Q | 7:4 positive and 3:0 negative maxima |
| 0 | 80 | ABB mode | 03 | 03 | 03 | 00 | Retain the BLK/ABB profile feeding the Bayer pipeline. | DS 22 | H | 124 → 123 | RW / sample | Q | 2:1 row selection, 0 automatic black balance enable |
| 0 | 8B | LSC red b2 | 40 | 20 | 20 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 59 → 58 | RW / sample | Q | 8-bit square channel coefficient |
| 0 | 8C | LSC green b2 | 40 | 20 | 20 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 60 → 59 | RW / sample | Q | 8-bit square channel coefficient |
| 0 | 8D | LSC blue b2 | 40 | 20 | 20 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 61 → 60 | RW / sample | Q | 8-bit square channel coefficient |
| 0 | 8E | LSC red b4 | 30 | 14 | 14 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 62 → 61 | RW / sample | Q | 8-bit fourth-order channel coefficient |
| 0 | 8F | LSC green b4 | 30 | 10 | 10 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 63 → 62 | RW / sample | Q | 8-bit fourth-order channel coefficient |
| 0 | 90 | LSC blue b4 | 30 | 14 | 14 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 64 → 63 | RW / sample | Q | 8-bit fourth-order channel coefficient |
| 0 | 91 | Signed b4 / LSC row center | 60 | 3C | 3C | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 65 → 64 | RW / sample | Q | 7 coefficient sign, 6:0 row center ×4 |
| 0 | 92 | LSC column center | 80 | 50 | 50 | 00 | Keep the shading model used with 20[0] and the existing optics. | DS 19 | H | 66 → 65 | RW / sample | Q | 7:0 column center ×4 |
| 0 | 93 | CC Matrix C11 | 44 | 48 | 48 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 97 → 96 | RW / sample | Q | 7:0 signed S1.6 R coefficient 1 |
| 0 | 94 | CC Matrix C12 | FE | 02 | 02 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 98 → 97 | RW / sample | Q | 7:0 signed S1.6 R coefficient 2 |
| 0 | 95 | CC Matrix C13 | FE | 07 | 07 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 99 → 98 | RW / sample | Q | 7:0 signed S1.6 R coefficient 3 |
| 0 | 96 | CC Matrix C21 | FE | E0 | E0 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 100 → 99 | RW / sample | Q | 7:0 signed S1.6 G coefficient 1 |
| 0 | 97 | CC Matrix C22 | 44 | 40 | 40 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 101 → 100 | RW / sample | Q | 7:0 signed S1.6 G coefficient 2 |
| 0 | 98 | CC Matrix C23 | FE | F0 | F0 | 00 | Retain the signed matrix used with color correction 20[5]. | DS 22–23 | H | 102 → 101 | RW / sample | Q | 7:0 signed S1.6 G coefficient 3 |
| 0 | 9F | Gamma_out0 | 10 | 10 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 125 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 0 |
| 0 | A0 | Gamma_out1 | 20 | 20 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 126 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 8 |
| 0 | A1 | Gamma_out2 | 38 | 38 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 127 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 16 |
| 0 | A2 | Gamma_out3 | 4E | 4E | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 128 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 24 |
| 0 | A3 | Gamma_out4 | 63 | 63 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 129 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 32 |
| 0 | A4 | Gamma_out5 | 76 | 76 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 130 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 40 |
| 0 | A5 | Gamma_out6 | 87 | 87 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 131 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 48 |
| 0 | A6 | Gamma_out7 | A2 | A2 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 132 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 64 |
| 0 | A7 | Gamma_out8 | B8 | B8 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 134 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 80 |
| 0 | A8 | Gamma_out9 | CA | CA | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 135 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 96 |
| 0 | A9 | Gamma_out10 | D8 | D8 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 136 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 112 |
| 0 | AA | Gamma_out11 | E3 | E3 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 137 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 128 |
| 0 | AB | Gamma_out12 | E9B* | EB | reset | 00 | Omit the RO write. The printed E9B default exceeds eight bits. EB is driver practice. | DS 23 / S,L | L | 138 → — | RO / sample | I | 7:0 RGB curve ordinate at input knee 144 |
| 0 | AC | Gamma_out13 | F0 | F0 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 139 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 160 |
| 0 | AD | Gamma_out14 | F8 | F8 | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 140 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 192 |
| 0 | AE | Gamma_out15 | FD | FD | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 141 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 224 |
| 0 | AF | Gamma_out16 | FF | FF | reset | 00 | Rely on the reset curve. DS labels this bank RO, while S and L attempt writes. | DS 23 / S,L | M | 142 → — | RO / sample | R | 7:0 RGB curve ordinate at input knee 256 |
| 0 | B1 | saturation_Cb | 30 | 40 | 40 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | H | 103 → 102 | RW / sample | Q | 7:0 Q3.5 Cb gain, 20 = unity |
| 0 | B2 | saturation_Cr | 30 | 40 | 40 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | H | 104 → 103 | RW / sample | Q | 7:0 Q3.5 Cr gain, 20 = unity |
| 0 | B3 | luma_contrast | 40 | 40 | 40 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | H | 105 → 104 | RW / sample | Q | 7:0 Q2.6 relative to contrast center |
| 0 | B6 | skin_Cb_center | E8 | E0 | E0 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | H | 106 → 105 | RW / sample | Q | 7:0 Cb detection center |
| 0 | BD | Edge_dec_sa_en / slope | — | 38 | 38 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | H | 107 → 106 | RW / sample | Q | 6:4 edge desaturation enable, 3:0 slope |
| 0 | BE | auto-gray mode / Sa_autogray | 12 | 36 | 36 | 00 | Preserve Y/chroma adjustments with 21 and 22[4]. | DS 23–24 | M | 108 → 107 | — (S,L write) / ? | Q | 5:4 automatic gray mode, 3:0 saturation point |
| 0 | C0 | Y_Gamma_out0 | — | 00 | 00 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 143 → 124 | RW / sample | Q | 7:0 luma ordinate at input knee 0 |
| 0 | C1 | Y_Gamma_out1 | — | 10 | 10 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 144 → 125 | RW / sample | Q | 7:0 luma ordinate at input knee 8 |
| 0 | C2 | Y_Gamma_out2 | — | 1C | 1C | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 145 → 126 | RW / sample | Q | 7:0 luma ordinate at input knee 16 |
| 0 | C3 | Y_Gamma_out3 | — | 30 | 30 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 146 → 127 | RW / sample | Q | 7:0 luma ordinate at input knee 24 |
| 0 | C4 | Y_Gamma_out4 | — | 43 | 43 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 147 → 128 | RW / sample | Q | 7:0 luma ordinate at input knee 32 |
| 0 | C5 | Y_Gamma_out5 | — | 54 | 54 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 148 → 129 | RW / sample | Q | 7:0 luma ordinate at input knee 40 |
| 0 | C6 | Y_Gamma_out6 | — | 65 | 65 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 149 → 130 | RW / sample | Q | 7:0 luma ordinate at input knee 48 |
| 0 | C7 | Y_Gamma_out7 | — | 75 | 75 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 150 → 131 | RW / sample | Q | 7:0 luma ordinate at input knee 64 |
| 0 | C8 | Y_Gamma_out8 | — | 93 | 93 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 151 → 132 | RW / sample | Q | 7:0 luma ordinate at input knee 96 |
| 0 | C9 | Y_Gamma_out9 | — | B0 | B0 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | H | 152 → 133 | RW / sample | Q | 7:0 luma ordinate at input knee 128 |
| 0 | CA | Y_Gamma_out10 | — | CB | CB | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | M | 153 → 134 | — (S,L write) / ? | Q | 7:0 luma ordinate at input knee 160 |
| 0 | CB | Y_Gamma_out11 | — | E6 | E6 | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | M | 154 → 135 | — (S,L write) / ? | Q | 7:0 luma ordinate at input knee 192 |
| 0 | CC | Y_Gamma_out12 | — | FF | FF | 00 | Retain the monotonic luma curve enabled by 21[1]. | DS 24 | M | 155 → 136 | — (S,L write) / ? | Q | 7:0 luma ordinate at input knee 255 |
| 0 | D0 | AEC_mode1 | CA | CB | CB | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 109 → 108 | RW / sample | Q | 7 reserved, 5 level/N-step exposure, 3:2 gain mode, 1 measure point, 0 skip mode |
| 0 | D1 | AEC_mode2 | 21 | 10 | 10 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 110 → 109 | RW / sample | Q | 7 fixed target, 6:4 frame interval, 3:2 close frames, 1 exposure/gain change, 0 dead zone |
| 0 | D2 | AEC_mode3 | 00 | 90 | 90 | F4 | Keep AEC enabled and the chosen meter/skin mode. | DS 25–26 | H | 111 → 110 | RW / gate | Q | 7 AEC enable, 6 map point, 5 color Y, 4 skin weight, 2 color select |
| 0 | D3 | AEC_target_Y | 48 | 48 | 48 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 112 → 111 | RW / sample | Q | 7:0 luminance target |
| 0 | D5 | AEC_high_low_range | F2 | F2 | F2 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 113 → 112 | RW / sample | Q | 7:4 high-pixel limit ×16, 3:0 low-pixel limit ×4 |
| 0 | D6 | AEC_ignore | 18 | 16 | 16 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 114 → 113 | RW / sample | Q | 4 ignore enable, 3:0 ignore count |
| 0 | D9 | AEC_skin_offset / R_offset | 88 | 00 | 00 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 118 → 117 | RW / sample | Q | 7:4 skin and 3:0 red offsets |
| 0 | DA | AEC_G_offset / B_offset | 88 | 00 | 00 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 119 → 118 | RW / sample | Q | 7:4 green and 3:0 blue offsets |
| 0 | DB | AEC_slow_margin / speed | 9 / 6* | 92 | 92 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 115 → 114 | RW / sample | Q | 7:4 slow margin ×4, 2:0 slow speed, 3 NA |
| 0 | DC | AEC_fast_margin / speed | 9 / 6* | A5 | A5 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 116 → 115 | RW / sample | Q | 7:4 fast margin ×4, 2:0 fast speed, 3 NA |
| 0 | DF | AEC_I_frames / D_ratio | 33 | 23 | 23 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 117 → 116 | RW / sample | Q | 5:4 integration period, 3:0 differential coefficient |
| 0 | E0 | AEC_I_stop_L_margin | 07 | 09 | 09 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 120 → 119 | RW / sample | Q | 6:0 low stop margin ×2 |
| 0 | E2 | Anti_flicker_step high | 00 | 00 | 00 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 229 → 211 | RW / sample | Q | 3:0 bits 11:8 of paired line count |
| 0 | E3 | Anti_flicker_step low | 96 | 78 | 78 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 230 → 212 | RW / sample | Q | 7:0 bits 7:0 of paired line count |
| 0 | E4 | exp_level_1 high | 02 | 00 | 00 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 231 → 213 | RW / sample | Q | 3:0 bits 11:8 of paired line count |
| 0 | E5 | exp_level_1 low | 58 | FE | FE | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 232 → 214 | RW / sample | Q | 7:0 bits 7:0 of paired line count |
| 0 | E6 | exp_level_2 high | 03 | 01 | 01 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 233 → 215 | RW / sample | Q | 3:0 bits 11:8 of paired line count |
| 0 | E7 | exp_level_2 low | 84 | E0 | E0 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 234 → 216 | RW / sample | Q | 7:0 bits 7:0 of paired line count |
| 0 | E8 | exp_level_3 high | 07 | 01 | 01 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 235 → 217 | RW / sample | Q | 3:0 bits 11:8 of paired line count |
| 0 | E9 | exp_level_3 low | 08 | E0 | E0 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 236 → 218 | RW / sample | Q | 7:0 bits 7:0 of paired line count |
| 0 | EA | exp_level_4 high | 0D | 01 | 01 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 237 → 219 | RW / sample | Q | 3:0 bits 11:8 of paired line count |
| 0 | EB | exp_level_4 low | 7A | E0 | E0 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 26 | H | 238 → 220 | RW / sample | Q | 7:0 bits 7:0 of paired line count |
| 0 | EC | Max_exp_level / Exp_min_l high | 20 | 20 | 20 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 1 → 1 | RW / sample | Q | 5:4 maximum level, 3:0 minimum exposure high bits |
| 0 | ED | Exp_min_l low | 04 | 04 | 04 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 121 → 120 | RW / sample | Q | 7:0 minimum exposure low byte |
| 0 | EE | Max_post_dg_gain | C0 | A0 | A0 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 122 → 121 | RW / sample | Q | 7:0 Q2.6 postgain limit, DS annotates ×3 |
| 0 | EF | Max_pre_dg_gain | 60 | 40 | 40 | 00 | Retain the coupled metering/exposure profile with D2[7] enabled. | DS 25–26 | H | 123 → 122 | RW / sample | Q | 7:0 Q2.6 pregain limit, DS annotates ×1.5 |
| 0 | F0 | ABS_range_compesate / skip_frame | 3 (field*) | 02 | 02 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | M | 156 → 137 | RW / sample | Q | 7:4 range expansion ×4+3, 2:0 skipped frames |
| 0 | F1 | ABS_stop_margin | 02 | 01 | 01 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 157 → 138 | RW / sample | Q | 3:0 stop margin |
| 0 | F2 | Y_S_compesate / ABS_manual_K | 00 | 02 | 02 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 158 → 139 | RW / sample | Q | 7:4 compensation, 3:0 manual slope |
| 0 | F3 | Y_stretch_limit | 30 | 30 | 30 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 159 → 140 | RW / sample | Q | 6:0 stretch limit |
| 0 | F7 | Big_win_x0 | 04 | 04 | 04 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 160 → 141 | RW / sample | Q | 5:0 measurement left column ×4 |
| 0 | F8 | Big_win_y0 | 02 | 02 | 02 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 161 → 142 | RW / sample | Q | 5:0 measurement top row ×4 |
| 0 | F9 | Big_win_x1 | 98 | 9F | 9F | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 162 → 143 | RW / sample | Q | 7:0 measurement right column ×4 |
| 0 | FA | Big_win_y1 | 70 | 78 | 78 | 00 | Preserve black stretch or statistics coordinates used by the automatic ISP. | DS 27 | H | 163 → 144 | RW / sample | Q | 7:0 measurement bottom row ×4 |
| 1 | 00 | AWB_RGB_high_low | F5 | F5 | F5 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 165 → 146 | RW / sample | Q | 8-bit gray-pixel RGB selection range |
| 1 | 02 | AWB_Y_to_C_diff2 | 18 | 20 | 20 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 166 → 147 | RW / sample | Q | 8-bit gray-pixel criterion |
| 1 | 04 | AWB_C_max | 02 | 10 | 10 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 167 → 148 | RW / sample | Q | 8-bit chroma limit |
| 1 | 05 | AWB_C_inter | 22 | 08 | 08 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 168 → 149 | RW / sample | Q | 8-bit upper boundary slope |
| 1 | 06 | AWB_C_inter2 | 40 | 20 | 20 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 169 → 150 | RW / sample | Q | 8-bit lower boundary slope |
| 1 | 08 | AWB_C_max_big | 50 | 0A | 0A | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 170 → 151 | RW / sample | Q | 8-bit chroma limit in big-C mode |
| 1 | 0A | AWB_number_limit | 90 | A0 | A0 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 28 | H | 171 → 152 | RW / sample | Q | 8-bit sample number limit |
| 1 | 0B | Kwin_ratio / Sel_point / Skip_mode | 6,0,0* | 60 | 60 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 172 → 153 | RW / sample | Q | 6 block threshold select, 5:4 validity, 2 sample location, 1:0 skip mode |
| 1 | 0C | Kwin_thd | 06 | 08 | 08 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 173 → 154 | RW / sample | Q | 4:0 block minimum (width column says three) |
| 1 | 0E | Small_win_width_step | 49 | 44 | 44 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 174 → 155 | RW / sample | Q | 7:0 measurement cell width step |
| 1 | 0F | Small_win_height_step | 36 | 32 | 32 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 175 → 156 | RW / sample | Q | 7:0 measurement cell height step |
| 1 | 10 | AWB_yellow_TH / big_C_limit | 42 | 41 | 41 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 176 → 157 | RW / sample | Q | 7:4 yellow threshold, 3:0 large-chroma limit |
| 1 | 11 | AWB_mode | 0F | 37 | 37 | 00 | Keep reserved AWB tuning confirmed by S and L. | DS 29 | L | 177 → 158 | RW / ? | U | 8-bit reserved setting |
| 1 | 12 | AWB_adjust_speed / margin | 42 | 22 | 22 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 178 → 159 | RW / sample | Q | 6:4 gain adjustment speed, 3:0 margin |
| 1 | 13 | AWB_every_N / light_ct_mode | 21 | 19 | 19 | 00 | Preserve the gray-pixel selection and adaptation criteria for 22[1]. | DS 29 | H | 179 → 160 | RW / sample | Q | 5:4 frame interval, 3 no FIR, 2 smoothing, 0 CT mode |
| 1 | 14 | AWB_set1 | — | 44 | 44 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 180 → 161 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 15 | AWB_set1 | — | 44 | 44 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 181 → 162 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 16 | AWB_set1 | — | C2 | C2 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 182 → 163 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 17 | AWB_set1 | — | A8 | A8 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 183 → 164 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 18 | AWB_set1 | — | 18 | 18 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 184 → 165 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 19 | AWB_set1 | — | 50 | 50 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 185 → 166 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 1A | AWB_set1 | — | D8 | D8 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 186 → 167 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 1B | AWB_set1 | — | F5 | F5 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 187 → 168 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 30 | Unlisted | — | 03 | 03 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 196 → 177 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 31 | Unlisted | — | 40 | 40 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 197 → 178 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 32 | Unlisted | — | 10 | 10 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 198 → 179 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 33 | Unlisted | — | E0 | E0 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 199 → 180 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 34 | Unlisted | — | E0 | E0 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 200 → 181 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 35 | Unlisted | — | 00 | 00 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 201 → 182 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 36 | Unlisted | — | 80 | 80 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 202 → 183 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 37 | Unlisted | — | 00 | 00 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 203 → 184 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 38 | Unlisted | — | 04 | 04 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 204 → 185 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 39 | Unlisted | — | 09 | 09 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 205 → 186 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3A | Unlisted | — | 12 | 12 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 206 → 187 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3B | Unlisted | — | 1C | 1C | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 207 → 188 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3C | Unlisted | — | 28 | 28 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 208 → 189 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3D | Unlisted | — | 31 | 31 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 209 → 190 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3E | Unlisted | — | 44 | 44 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 210 → 191 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 3F | Unlisted | — | 57 | 57 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 211 → 192 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 40 | Unlisted | — | 6C | 6C | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 212 → 193 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 41 | Unlisted | — | 81 | 81 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 213 → 194 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 42 | Unlisted | — | 94 | 94 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 214 → 195 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 43 | Unlisted | — | A7 | A7 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 215 → 196 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 44 | Unlisted | — | B8 | B8 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 216 → 197 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 45 | Unlisted | — | D6 | D6 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 217 → 198 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 46 | Unlisted | — | EE | EE | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 218 → 199 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 47 | Unlisted | — | 0D | 0D | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 219 → 200 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 50 | Close_frame_en / number | 00 | — | reset (bit 4 clear) | 10 | Check that reset left frame suppression disabled. | DS 27–28 | H | — → — | RW / gate | O | 4 suppress selected VSYNC frames, 3:0 frame selection pool |
| 1 | 54 | subsample | 03 | — | 11 | FF | Program driver-defined 1:1 VGA ratio. DS reset value differs. | DS 28 / esp32 driver,L | H | — → 206 | RW / gate | O | 7 row use/cut, 6:4 row ratio, 3 column use/cut, 2:0 column ratio |
| 1 | 62 | Unlisted | — | F7 | F7 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 220 → 201 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 63 | Unlisted | — | 68 | 68 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 221 → 202 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 64 | Unlisted | — | D3 | D3 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 222 → 203 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 65 | Unlisted | — | D3 | D3 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 223 → 204 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 66 | Unlisted | — | 60 | 60 | 00 | Keep the established ordered write found in both S and L. | DS 27–29 (absent) / S,L | L | 224 → 205 | — / ? | U | No published field map, matching explicit address/value in Linux and S |
| 1 | 70 | AWB_set2 | — | 40 | 40 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 188 → 169 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 71 | AWB_set2 | — | 58 | 58 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 189 → 170 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 72 | AWB_set2 | — | 30 | 30 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 190 → 171 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 73 | AWB_set2 | — | 48 | 48 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 191 → 172 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 74 | AWB_set2 | — | 20 | 20 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 192 → 173 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 75 | AWB_set2 | — | 60 | 60 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 193 → 174 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 77 | AWB_set2 | — | 20 | 20 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 194 → 175 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |
| 1 | 78 | AWB_set2 | — | 32 | 32 | 00 | Keep the established ordered write found in both S and L. | DS 29 / S,L | L | 195 → 176 | RW (reserved) / ? | U | Reserved byte within AWB set, field meanings unpublished |

## Common reset and page-select register

| Page | Address | Register | Default | Previous value | New value | Verification mask | Justification | Reference | Confidence | Old → new ROM index | Access / readback | Class | Fields and function |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| unknown | FE | Rest related (reset / page_select) | — | 00 | 00 | 00 | Select page 0 before reading identification. | DS 13 / esp32 driver,DVP | H | pre-ID → pre-ID | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 0 | FE | Rest related (reset / page_select) | — | F0 | 80 | 00 | Issue soft reset using the Espressif DVP sequence and clear NA bits. | DS 13 / esp32 driver,DVP | H | reset → reset | RW / command | X | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| unknown after reset | FE | Rest related (reset / page_select) | — | 00 | 00 | 00 | Explicit first table bank. | DS 13 / esp32 driver,DVP | H | 0 → 0 | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 0 | FE | Rest related (reset / page_select) | — | 01 | 01 | 00 | Enter AWB/tuning bank. | DS 13 / esp32 driver,DVP | H | 164 → 145 | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 1 | FE | Rest related (reset / page_select) | — | 00 | 00 | 00 | Return to blanking and AEC bank. | DS 13 / esp32 driver,DVP | H | 225 → 207 | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 0 | FE | Rest related (reset / page_select) | — | 00 | 00 | 00 | Retain the original explicit page-0 terminator. | DS 13 / esp32 driver,DVP | H | 239 → 221 | RW / command | R | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 0 | FE | Rest related (reset / page_select) | — | — | 01 | 00 | Select page 1 for subsampling and close-frame checks. | DS 13 / esp32 driver,DVP | H | — → verify | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |
| 1 | FE | Rest related (reset / page_select) | — | — | 00 | 00 | Select page 0 for all remaining checks, including the final format read. | DS 13 / esp32 driver,DVP | H | — → verify | RW / command | M | 7 soft reset, 6:5 NA, 4 active-low CISCTL restart, 3:1 NA, 0 bank |

## Register-map qualifications

- P0:33–35, 52 and 9F–AF have an explicit RO designation in the register map. S and L nevertheless contain writes there. The final ROM omits those writes. P0:52's description permits manual gain with AEC disabled. P0:AB's “0xe9b” cannot be an eight-bit reset value. Read the actual curve with a diagnostic SCCB session if the corrected build changes tonal response. Neither the writeability nor the actual reset value of that knee has been established on this module.
- For P0:66 and F0 the printed default is a single subfield-sized value next to a multipart register. For DB/DC the margin defaults to 9, the three-bit speed to 6, and bit 3 is NA. For P1:0B the separate defaults and field widths do not establish an unambiguous whole-byte reset. P0:BE and P0:CA–CC have blank access cells. Both drivers program them. P1:0C's width column and its field description disagree. P0:28's width column likewise understates its two implemented fields.
- P0:18/19 are marked NA, P1:11/14–1B/70–75/77–78 are reserved, and P1:30–47/62–66 have no published map. Their established values and relative order are preserved. In particular P1:46 has no documented connection to the crop controller at P0:46.
- The V1.0 map calls P0:03[3:0] the high exposure bits and P0:04 the low byte. P0:22[0] is NA, P0:22[2] is ABS, and P0:D2[7] enables AEC. The Espressif register header's exposure packing and AEC/AGC annotations disagree. It also labels P0:F7–FA as subsampling coordinates. The manufacturer lists a statistics window. The ROM keeps these fields for measurement and uses P1:54 for output sampling.
- The Espressif header describes P0:23 as a two-bit mode and P0:24 as a four-bit format. The manufacturer assigns three independent effects and a five-bit format selector. Reading all documented format bits distinguishes RGB565 (06) from the diagnostic R/G/B-only selections (14–16).
- V1.0 calls 2E[0] test image type 2. Linux menu index 1 is “Test Image 1”. Espressif labels its bit-0 control a color bar. Use numeric selection and measure the actual image. No published sequence of bit-exact RGB565 patches was found.

## Other registers considered

| Page and address | Decision and dependency |
|---|---|
| P0:03/04, 51, D4 | Exposure, pregain and average Y are useful live probes. AEC may update them. Pair exposure bytes coherently for timing diagnostics. DS pp. 10, 18, 25. |
| P0:29–2C | Bypass (29 default 83, including cleared first/second switch and bypass selects), clock gating (2A default FF) and dithering (2B/2C default 00) use reset behavior. DS does not establish a general RGB565 swap control in 29. Inspect if format reads correctly but the pin pattern disagrees. DS p. 16. |
| P0:47–4C | Crop coordinates and dimensions are inactive with 46[7]=0. Enabling crop would also require programming and checking these bounds. DS p. 17. |
| P1:50–53,55–59 | Check close-frame enable at 50[4]. 51/52 frame mask is inactive. Retain reset P1:53=82, 55=03, 56–59=00 with unity ratios at 54. Subsample PCLK gating in 53[7] is a separate control. DS pp. 27–28. |
| P0:81–8A / 9C–9E | ABB thresholds/current black values and CC offsets. ABB outputs may track the scene. The supplied profile has no calibration evidence for changing these reset values. DS pp. 22–23. |
| P0:B0 / B4–B5 / BA–BB | Overall saturation may track auto saturation. Center and signed luma offset use defaults 80/00. Fixed Cb/Cr only applies with 23[1] set. DS pp. 23–24. |
| P0:2E | Added a normal-mode write and a test-image build choice. Verify skin-map and both test bits with mask 0B. DS pp. 16–17. |
