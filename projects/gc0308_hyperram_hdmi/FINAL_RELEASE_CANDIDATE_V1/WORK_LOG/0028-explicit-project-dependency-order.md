# 0028 — Explicit project dependency order

Date: 2026-11-29  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Change
Reordered the Candidate GPRJ FileList so that VHDL design units are listed before their direct-instantiation users:
- `i2c_master_nack.vhd` before `camera_interface.vhd`
- all VHDL dependencies before the top-level
- Verilog SVO/PLL/CLKDIV wrappers before the mixed-language top-level
- stale HyperRAM generated VHDL remains disabled

This makes the intended analysis order explicit instead of relying on the IDE to infer source dependencies.

## Validation
- Confirmed every file referenced by the GPRJ exists in the Candidate directory tree.
- No Gowin compile was run; source-order acceptance and mixed-language elaboration still require IDE verification.
