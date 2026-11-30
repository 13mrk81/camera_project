# 0015 — Clock-resource feasibility for combined camera, HyperRAM and HDMI

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Confirmed resource constraint

Tang Nano 4K / GW1NSR-LV4C has two PLL resources. The existing camera + HyperRAM top currently uses both:
- PLL #1: 8 MHz board input -> 24 MHz camera/control clock.
- PLL #2: 24 MHz input -> 96 MHz HyperRAM memory clock.

The Sipeed `hdmi_720p` reference also uses a PLL:
- 27 MHz board reference -> 125.875 MHz serializer clock.
- Gowin CLKDIV with DIV_MODE=5 -> 25.175 MHz pixel clock.

Therefore, simply adding the reference HDMI PLL to the existing two-PLL camera/HyperRAM design is not resource-feasible.

## Candidate to investigate (not yet selected or implemented)

A plausible two-PLL arrangement is:
- PLL #1 retained: 8 MHz -> 24 MHz for GC0308 and HyperRAM controller reference clock.
- PLL #2 moved to the 27 MHz board reference: 125.875 MHz serializer clock.
- Gowin CLKDIV /5 from 125.875 MHz: 25.175 MHz pixel clock.
- Feed the same 125.875 MHz PLL output to the HyperRAM IP memory-clock input, after regenerating the HyperRAM IP for the corresponding memory frequency and reviewing all timing parameters.

This is only a feasibility candidate. The current HyperRAM IP configuration is explicitly `MEMORY_CLK=96` and `Memory_Clock=96`; the generated encrypted IP must not be assumed to work correctly at 125.875 MHz merely because the W956x8MKY device's data sheet permits a higher external clock. Gowin IP regeneration and timing validation are mandatory.

## Why the candidate is attractive

It potentially shares the second PLL output between:
- HyperRAM memory clock (high-speed interface clock).
- HDMI TMDS serializer clock (125.875 MHz).
- HDMI pixel clock derived through the dedicated CLKDIV /5 primitive.

This avoids asking the FPGA for a third PLL, while preserving the original 8 -> 24 MHz camera clock.

## Checks required before implementing the top-level

1. Confirm the exact PLLVR output frequency and CLKDIV output phase/ratio in Gowin 1.9.11.03 Education.
2. Regenerate `HyperRAM_Memory_Interface_Top` with the correct memory-clock setting supported by the IP generator (125.875 MHz or its supported rounded setting).
3. Review generated HyperRAM latency, refresh, read/write timing and clock-domain assumptions.
4. Confirm `usr_clk` behavior and whether the writer/reader FSMs may run at the new clock frequency.
5. Recalculate cycle-based gaps/timeouts currently expressed for 96 MHz.
6. Run the existing HyperRAM self-test and full camera capture/write/read regression at the new clock before enabling HDMI.
7. Check PLL and CLKDIV placement, clock constraints, TMDS output timing and OSER10 requirements.

## Rejected shortcut

Do not keep the current 96 MHz HyperRAM IP configuration and simply feed it 125.875 MHz. The generated controller's timing parameters are tied to its configured memory clock. That would be an unsupported clock change.

## Current status

Analysis only. No PLL, HyperRAM IP or top-level RTL has been changed as part of this investigation.
