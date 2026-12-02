# HDMI output setup — Tang Nano 4K

Historical notes for the one-frame baseline. The buildable continuous test is
[synthetic_camera_hdmi.gprj](synthetic_camera_hdmi.gprj), described in
[README.md](README.md).

## RTL output path

`svo_enc` generates raster timing and RGB888 pixels. Three `svo_tmds` instances encode red, green, and blue into 10-bit TMDS symbols. `hdmi_tmds_output` then:

1. Serializes each 10-bit symbol with Gowin `OSER10`.
2. Generates the TMDS clock lane as five high bits followed by five low bits.
3. Drives the four differential pairs through `TLVDS_OBUF`.

Lane assignment follows the Sipeed Tang Nano 4K reference:
- `tmds_d_p/n[0]`: Blue
- `tmds_d_p/n[1]`: Green
- `tmds_d_p/n[2]`: Red
- `tmds_clk_p/n`: TMDS clock

## Clock IP configuration required in Gowin IDE

The RTL now expects these clock IP configurations:

| IP instance | Input | Output | Purpose |
|---|---:|---:|---|
| `Gowin_PLLVR_1` | `clk8 = 8 MHz` | `clk120 = 120 MHz` + `pll120_locked` | OSER10 5x clock |
| `Gowin_CLKDIV` | `clk120 = 120 MHz` | `clk24 = 24 MHz` | Pixel clock, divide by 5 |
| `Gowin_PLLVR` | `clk24 = 24 MHz` | `clk96 = 96 MHz` | HyperRAM memory clock |

Important:
- Reconfigure the existing `Gowin_PLLVR_1` IP from 24 MHz output to 120 MHz output and expose its `lock` output as `pll120_locked`.
- Generate/add a `Gowin_CLKDIV` IP with divide mode 5 and the interface ports `clkout`, `hclkin`, and `resetn`.
- Keep `Gowin_PLLVR` at 24 MHz input / 96 MHz output.
- The divider reset is driven by `key2_n_i and pll120_locked`; this avoids a reset/clock startup deadlock and holds the pixel clock off until the 5x PLL is locked.
- The design assumes `clk8` is actually 8 MHz. If the board clock is different, the PLL input/output settings must be recalculated. The Tang Nano 4K's documented onboard oscillator is 27 MHz; this design follows the existing top-level `clk8` assumption, so confirm that `clk8` is your separate 8 MHz source (previously routed on your setup) rather than the onboard oscillator.
- The Gowin HyperRAM IP's `clk_out` is specified as half of `memory_clk`; with 96 MHz memory clock, the writer/reader user domain is 48 MHz.

## Raster mode currently selected

The existing `svo_enc` defaults are:
- Active: 640 × 480
- Horizontal porch/sync/back: 24 / 56 / 80
- Vertical porch/sync/back: 3 / 4 / 13
- Totals: 800 × 500
- Pixel clock: 24 MHz
- Refresh: 60 Hz

This is a custom 640×480@60 raster, not the conventional VESA 640×480 timing. Some displays may reject it. If the monitor does not lock, use a standard timing mode and recalculate both pixel and 5x clocks.

## Pin constraints

The file `constraints/hdmi_tang_nano_4k.cst` contains the official Sipeed Tang Nano 4K HDMI positive-pair locations. Merge those lines into the active project .cst file; do not replace existing camera, HyperRAM, clock, or reset constraints.

## Gowin project integration

Add these VHDL sources to the project:
1. `hdl/svo_enc.vhd`
2. `hdl/svo_tmds.vhd`
3. `hdl/hdmi_tmds_output.vhd`
4. `hdl/Test3_24MHz_Synthetic_HyperRAM.vhd`

Also add the generated Gowin clock IPs and the existing HyperRAM IP. The `OSER10` and `TLVDS_OBUF` instances are device primitives and are not intended to be simulated by GHDL.

## Simulation boundary

For GHDL simulation, do not elaborate this physical output stage. Test the parallel TMDS symbols from the three `svo_tmds` encoders, or provide simulation-only behavioral models for `OSER10` and `TLVDS_OBUF`. The physical Gowin primitives are only needed for synthesis/board output.
