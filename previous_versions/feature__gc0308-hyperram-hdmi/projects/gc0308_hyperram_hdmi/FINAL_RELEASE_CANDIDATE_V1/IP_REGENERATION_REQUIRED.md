# IP regeneration required — FINAL_RELEASE_CANDIDATE_V1

## Camera PLL: 27 MHz -> 24 MHz
Board reference clock is 27 MHz on FPGA pin 45. Regenerate `Gowin_PLLVR_1` from the local IPC:
- CLKIN_FREQ = 27 MHz
- CLKOUT_FREQ = 24 MHz
- staged candidate selectors: IDIV_SEL=8, FBDIV_SEL=7, ODIV_SEL=32
- derived PFD=3 MHz, CLKOUT=24 MHz, VCO=768 MHz

Confirm that Gowin IP Core Generator accepts the parameters for GW1NSR-4C and that regenerated output is 24 MHz. The staged manual VHDL values are not a substitute for regeneration.

## Video PLL: 27 MHz -> 126 MHz
`Gowin_PLLVR.v` currently uses Sipeed reference selector values IDIV_SEL=2, FBDIV_SEL=13, ODIV_SEL=8, yielding 126 MHz from 27 MHz. The candidate IPC is aligned to 126 MHz. Regenerate/confirm the wrapper output.

## Pixel clock
`Gowin_CLKDIV` uses DIV_MODE=5:
- 126 MHz / 5 = 25.2 MHz pixel clock
- SVO mode `640x480V`, totals 800 x 525, nominal 60 Hz.

## HyperRAM — mandatory
The `hyperram_memory_interface.vhd` in this snapshot is the old protected generated file produced for 96 MHz and remains disabled in GPRJ. Regenerate `HyperRAM_Memory_Interface_Top` from the local IPC with:
- GW1NSR-4C
- W956x8MKY
- DQ x8
- address width 22
- Burst Mode 32
- MEMORY_CLK = 126 MHz
- VHDL output

Verify port list, user clock output, read-valid latency, BL32 beat count and command spacing against the arbiter RTL before enabling it in GPRJ.

**Never enable/program the old 96 MHz generated HyperRAM source with a 126 MHz memory clock.**
