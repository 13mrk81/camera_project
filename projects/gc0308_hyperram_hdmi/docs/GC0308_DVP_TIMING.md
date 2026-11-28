# GC0308 DVP Timing and Format Notes

Status: datasheet-based interpretation; electrical timing and pixel ordering still require board confirmation.

## Register profile used by the project

| Register | Value | Meaning relevant to this design |
|---|---:|---|
| P0:0x09 / 0x0A | 0x01 / 0xE8 | Window height 488; datasheet defines VGA valid lines as window height minus 8 = 480 |
| P0:0x0B / 0x0C | 0x02 / 0x88 | Window width 648; datasheet defines VGA output width as window width minus 8 = 640 |
| P0:0x24 | 0xA6 | Output format field 0x06 selects RGB565; the camera-interface FSM has a dedicated readback check for this register |
| P0:0x25 | 0x0F | Enables data, PCLK, HSYNC and VSYNC outputs |
| P0:0x26 | 0x03 | Selects high-valid HSYNC/VSYNC signal levels; the datasheet timing convention is VSYNC low-active and HSYNC high-active |
| P0:0x28 | 0x00 | MCLK output divider field is zero, i.e. divide by one; no extra PCLK division is selected |

The datasheet's VGA timing description gives Vt = window_height - 8 and win_width = final_output_width + 8. This matches the project capture dimensions of 640x480 and 1280 DVP bytes per active line.

## Sync interpretation

The GC0308 timing section explicitly describes VSYNC as low-active and HSYNC as high-active. In the configured profile:
- cam_vsync is low during the vertical sync/blanking pulse and high during active frame time;
- cam_hsync is high during active line time;
- the capture FSM therefore waits for cam_vsync to rise before capture and ends the frame when it falls;
- the VFB input is named VS_N and expects a negative-polarity sync pulse, so the adapter carries raw cam_vsync transitions into its FIFO and presents the same low-active pulse after the pixel data's FIFO latency.

Do not invert cam_vsync merely because the signal is named VS_N. The signal's low interval is the sync pulse; its high interval is active frame time.

## Clock interpretation

The project-local TMDS PLL produces a nominal 23.203125 MHz camera XCLK (371.25 MHz / 16). P0:0x28=0 selects divide-by-one at the sensor output divider stage, so no additional PCLK division is configured. The SDC currently uses 43.097 ns as a nominal PCLK period. Confirm the actual sensor PCLK on the board and replace the SDC period if measured output differs.

Important caveat: P0:0x26[5:4] control whether PCLK is allowed around HSYNC/VSYNC. The current value 0x03 clears both bits. The camera capture FSM and the FIFO adapter observe VSYNC transitions only on cam_pclk edges. Verify with a scope that the sensor provides enough PCLK edges around both VSYNC transitions for the low-active sync pulse to be observed. The adapter unit test currently assumes PCLK continues through the sync interval; it does not model clock gating.

The datasheet specifies up to 30 fps at 24 MHz in VGA mode. The selected XCLK is slightly below 24 MHz; actual frame rate also depends on blanking and exposure control, so measure it rather than assuming 30 fps.

## RGB565 byte order

The existing RGB565 frame packer preserves incoming byte order. The project's previous MATLAB capture-processing script interprets byte 0 as the high byte and byte 1 as the low byte of each RGB565 pixel. The new adapter uses the same convention:

    pixel = {first_byte, second_byte}

This is a project-consistent convention, not yet an independent electrical measurement of the sensor output. Verify with a known color pattern or a captured frame before treating the channel order as final.

## Verification still required

- Measure XCLK and cam_pclk with an oscilloscope or logic analyzer.
- Confirm VSYNC low pulse and HSYNC active-high line timing at the FPGA pins.
- Confirm exactly 1280 valid bytes per line and 480 active lines.
- Capture known colors and verify RGB565 byte order/channel placement.
- Check that the VFB receives 640 continuous DE cycles per line and sees VS_N low during vertical sync.
