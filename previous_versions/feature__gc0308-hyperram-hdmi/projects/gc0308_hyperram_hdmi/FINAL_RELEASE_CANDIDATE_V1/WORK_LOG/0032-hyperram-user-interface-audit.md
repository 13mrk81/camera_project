# 0032 — HyperRAM user-interface, address, command interval and service budget audit

Date: 2026-11-29  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Reference
Compared Candidate's IPC/arbiter/address map with Gowin HyperRAM Memory Interface IP User Guide IPUG944-2.1E:
https://cdn.gowinsemi.com.cn/IPUG944E.pdf

Key guide points:
- x8 HyperRAM user interface has a 32-bit data word.
- User address is a 16-bit-word address (2 bytes per address unit).
- Burst Mode 32 advances the continuous-operation user address by burst length / 2 = 16.
- `cmd=0` is read; `cmd=1` is write.
- user `clk_out` is Memory Clk / 2.
- BL32 minimum Tcmd interval is 19 user clocks at memory speeds up to 166 MHz.
- W956x8MKY maximum operating frequency in the device table is 200 MHz.

## Arithmetic audit
One 640x480 RGB565 frame:
- 640×480×2 = 614,400 bytes
- 614,400/4 = 153,600 32-bit beats
- 153,600/8 = 19,200 BL32 bursts
- 19,200×16 = 307,200 16-bit-word address units
- 307,200×2 = 614,400 bytes

Four-slot map:
- bases 0, 307,200, 614,400, 921,600
- end-exclusive address 1,228,800
- total mapped bytes 2,457,600
This is in range for 22-bit user addressing and nominal 8 MB W956x8MKY.

## Clock / throughput arithmetic
- Memory Clk=126 MHz from Candidate video PLL.
- expected IP user clock =63 MHz.
- current arbiter command interval=21 cycles; documented minimum=19 cycles at 126 MHz.
- simplified BL32 transaction cadence: 8×4×63/21 =96 MB/s.
- required write data for 30 fps =18.432 MB/s.
- required read data for 60 Hz replay =36.864 MB/s.
- aggregate =55.296 MB/s.
- ideal cadence margin =96/55.296≈1.74.

This is not a controller measurement. The IP's published 42% BL32 efficiency is a guide-level aggregate figure; do not multiply or combine it with this command-cadence estimate as if both were independently guaranteed.

## Conclusion / blocker
The address stride, frame-size arithmetic, command polarity and 21-cycle interval are logically aligned with the published IP guide. The encrypted generated HyperRAM source is still the prior 96 MHz artifact and remains disabled. It cannot be used at 126 MHz. Regenerate with V1.9.11.03 Education at 126 MHz, then inspect actual ports and confirm command acceptance, write beat alignment, read-valid latency/count, turnaround and calibration before enabling/programming it.

## Validation boundary
Static documentation/source arithmetic only. No IP regeneration, GHDL, Gowin compile, synthesis, P&R or board test occurred.
