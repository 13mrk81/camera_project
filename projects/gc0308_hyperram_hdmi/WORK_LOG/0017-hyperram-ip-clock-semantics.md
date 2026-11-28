# 0017 — Verify HyperRAM IP clock and address semantics

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

## Official IP-guide checks

Reviewed Gowin HyperRAM Memory Interface IP User Guide IPUG944-2.1E (official Gowin PDF).

Confirmed details relevant to this branch:

1. The IP's clk_out is the user-design clock at 1/2 of Memory Clk (Ports List, p.14). Therefore, with the existing 96 MHz memory clock, the user FSM clock is nominally 48 MHz. If memory_clk were changed to 125.875 MHz, the user clock would nominally become 62.9375 MHz; all cycle-counted gaps and timeouts in that domain would change in absolute time.
2. For continuous address operations, the user address increments by burst length / 2 (p.9). With Burst Mode = 32, the increment is 16. This supports the current G_BURST_ADDR_STRIDE=16 assumption for the documented IP addressing convention.
3. The command value is 0 for Read and 1 for Write (p.10), consistent with the current adapter and writer conventions.
4. For W956x8MKY, the guide lists maximum operating frequency 200 MHz. Burst-32 efficiency is listed as 42% (p.4). The parameter table lists device-dependent memory-clock ranges including 50–166 MHz (p.16); the exact range exposed by the installed V1.9.11.03 Education generator for this legacy generated IP still needs local confirmation.

Official source:
https://cdn.gowinsemi.com.cn/IPUG944E.pdf

## Consequences for the 30 fps assessment

- The original top's write FSM and read adapter run on usr_clk, not directly on the 96 MHz PHY clock. Their current cycle parameters must be interpreted at 48 MHz.
- If the PLL2 output is changed to 125.875 MHz and the IP is regenerated, the user clock will also change to approximately 62.9375 MHz. Any cycle-based G_CMD_INTERVAL_CYCLES, write burst gaps, timeout counters, and reset-stability counters must be re-evaluated in time units, not copied unchanged.
- The documented address stride of 16 is no longer merely an inherited assumption; it matches the IP guide for burst length 32. Still, validate against the exact legacy IP generator/version and its reference design before considering the reader proven.
- The bandwidth estimate from 0016 remains a theoretical guide-level bound. The IP guide's efficiency is an aggregate performance figure, not a guarantee for this project's command cadence.

## Current status

No RTL, PLL or IP configuration changed. This entry records documentation-based verification only. No simulation, synthesis, P&R or board test was run.
