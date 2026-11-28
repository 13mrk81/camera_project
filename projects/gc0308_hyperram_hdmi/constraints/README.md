# Constraints

Initial files:
- gc0308_hyperram_hdmi.cst: Tang Nano 4K board pins.
- gc0308_hyperram_hdmi.sdc: 27 MHz board clock, 159 MHz memory clock, 79.5 MHz DMA clock, 371.25 MHz TMDS serializer, 74.25 MHz pixel clock, 23.203125 MHz camera XCLK and camera PCLK/pixel clocks.

Key pin assignments:
- Board clock: pin45; reset (KEY2): pin15.
- Camera XCLK: pin33; SCCB SCL/SDA: pins44/46.
- Camera VSYNC/HSYNC/PCLK: pins43/42/41.
- Camera D[7:0]: pins22,21,17,19,20,18,16,23.
- TMDS clock/data lanes: pin pairs 28/27, 30/29, 32/31, 35/34.
- Status LED: pin10, active-low (low means healthy/ready).

HyperRAM ports are auto-placed by the Gowin HyperRAM IP in the baseline projects. The previous GC project PNR report shows CK P1-13, CK_N P1-14, CS_N P1-15, RESET_N P1-22, DQ[0..7] P1-19/18/17/16/10/9/8/7 and RWDS P1-6. Compare the integrated project's PNR pin report against those exact locations before programming.

The camera PCLK period in the SDC is provisional at 43.097 ns, based on the proposed 23.203125 MHz XCLK and P0:0x28=0 divide-by-one setting. Measure the actual sensor PCLK. Also verify PCLK continuity around VSYNC transitions because P0:0x26[5:4] are clear in the current profile. Review all generated-clock and CDC reports in Gowin; broad false-path exceptions are intentionally not added before inspecting the protected IP crossings.
