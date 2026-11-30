# 0030 — Connect ELVDS_OB outputs through the design top-level

Date: 2026-11-29  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Finding
The transmitter's three data-channel `ELVDS_OBUF` instances and the TMDS clock buffer had their `OB` pins connected only to internal nets named `*_unused`. The design exposed only the P outputs at the top-level. This pattern matches the reported Gowin PA2014 condition: a primitive output pin is not connected to a top-level port.

## Correction
- Added `O_tmds_clk_n` and `O_tmds_data_n[2:0]` outputs to the VHDL top-level entity.
- Added the same N-side ports to the `svo_stream_tx` component interface and mapped them at the instance.
- Added N-side ports to the Verilog `svo_stream_tx` module.
- Connected `ELVDS_OBUF.OB` directly to the corresponding N-side top-level outputs.
- Removed the internal `*_unused` wires.
- Kept the Sipeed differential pair pin-location constraints on the P-side ports; did not invent duplicate N-side IO_LOC constraints.

## Validation
Static source checks confirm the VHDL top-level ports, component declaration, instance mapping, Verilog port declarations and OB connections are all present. No Gowin synthesis/P&R was run; absence of PA2014 must be checked in the actual tool report.
