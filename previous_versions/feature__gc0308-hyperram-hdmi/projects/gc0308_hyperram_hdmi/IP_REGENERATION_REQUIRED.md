# Required Gowin IP regeneration before compiling

The top-level clock plan reuses the board's two PLLs:

- PLL #1: clk8 (8 MHz) -> clk24 (24 MHz), preserving the original camera/SCCB clock.
- PLL #2: hdmi_ref_clk (27 MHz) -> 125.875 MHz, using the Sipeed Tang Nano 4K HDMI reference PLL settings.
- Gowin CLKDIV: 125.875 MHz -> 25.175 MHz pixel clock.
- The same 125.875 MHz clock is connected to HyperRAM `memory_clk`.

The HyperRAM IP configuration in `src/hyperram_memory_interface/hyperram_memory_interface.ipc` is therefore set to `MEMORY_CLK=126` (MHz), the nearest integer configuration value to 125.875 MHz. The existing checked-in generated HyperRAM RTL was produced for 96 MHz and MUST NOT be used with this top-level.

In Gowin IDE V1.9.11.03:

1. Open `gc0308_hyperram_hdmi.gprj`.
2. Open the HyperRAM IP Core Generator entry at `src/hyperram_memory_interface/hyperram_memory_interface.ipc`.
3. Confirm target GW1NSR-4C, W956x8MKY, x8, 22-bit address, Burst Mode 32, 126 MHz.
4. Regenerate the IP output for VHDL at the existing `src/hyperram_memory_interface/` path.
5. Ensure the regenerated `HyperRAM_Memory_Interface_Top` source is included in the project.
6. Confirm the generated `clk_out` user clock is approximately 62.9375 MHz and re-check the BL32 timing constraints.

Do not compile or program with the old 96 MHz generated HyperRAM source connected to the 125.875 MHz memory clock.
