# HyperRAM IP restoration and clock configuration

The HyperRAM interface is restored from the known-good original camera project at
`gowin_cameradrive/src/hyperram_memory_interface/`.

## Proven HyperRAM configuration

The original working project uses:

- Device: GW1NSR-4C
- Memory: W956x8MKY
- Physical PSRAM width: 8
- User data width: 32 bits (`DQ_WIDTH=8`, generated user data width = 4 x DQ_WIDTH)
- Address width: 22
- Burst mode: 32
- Initial latency: 6
- Clock type: differential
- Drive strength: 34 ohm
- PASR: full
- Refresh: normal
- Memory clock: 96 MHz

The current project's checked-in generated VHDL file
`src/hyperram_memory_interface/hyperram_memory_interface.vhd` has the same
Git blob SHA as the original known-good project file. It is therefore retained
unchanged and enabled in the Gowin project. The stale temporary instantiation
template has been replaced with the original 8-bit physical / 32-bit user
interface template.

## Clock domains

- Shared camera/HyperRAM PLL: clk8 (8 MHz) -> clk96 (96 MHz) on `CLKOUT`, with `CLKOUTD` divided by `SDIV=4` producing clk24 (24 MHz). The 24 MHz output preserves GC0308 XCLK/SCCB and the HyperRAM IP reference-clock input; 96 MHz continues to drive `memory_clk`.
- HDMI PLL: hdmi_ref_clk (27 MHz) -> clk126 (126 MHz), retained for HDMI.
- Gowin CLKDIV: clk126 / 5 -> 25.2 MHz HDMI pixel clock.
- HyperRAM IP `memory_clk` is driven by clk96; its `clk_out` drives the
  HyperRAM user logic clock domain.

The shared PLL wrapper is configured for `FCLKIN=8`, `IDIV_SEL=0`,
`FBDIV_SEL=11`, and `ODIV_SEL=8`: this gives a 768 MHz VCO and
`CLKOUT=96 MHz`. Its divided output must remain enabled with
`CLKOUTD_SRC="CLKOUT"` and `DYN_SDIV_SEL=4`, producing 24 MHz.
If this PLL IP is regenerated, explicitly preserve these settings; the
default SDIV value of 2 would produce 48 MHz on `CLKOUTD` and break the
camera/HyperRAM reference-clock connection.

Do not change the HyperRAM IP back to 126 MHz while using the 96 MHz generated
IP. If the HyperRAM IP is intentionally regenerated in the future, preserve
the proven interface widths and make its MEMORY_CLK setting match the actual
clock connected to `memory_clk`.

## Current validation boundary

The RTL and project manifest have been statically reconciled against the
original HyperRAM IP configuration and interface. This does not constitute a
Gowin synthesis, place-and-route, timing-closure, or board-level validation.
