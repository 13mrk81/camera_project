# VHDL Translation of camera_hdmi/src

This directory mirrors the hand-written RTL found under `camera_hdmi/src`
on branch `study/hdmi-reference-designs`.

## Translation constraints

- Preserve module/entity interfaces, signal widths, constants, reset polarity,
  clock edges, state sequencing, pipeline depth, and arithmetic sizing.
- Do not optimize, repair, or otherwise alter the source behavior.
- Keep source modules separate; do not merge hierarchy.
- Vendor IP is represented only by component declarations where needed by
  `video_top`; its generated implementation is not copied or translated.

## Translated RTL

| Verilog source | VHDL translation |
|---|---|
| `testpattern.v` | `testpattern.vhd` |
| `video_top.v` | `video_top.vhd`, `Reset_Sync.vhd`, `key_flag.vhd` |
| `syn_code/syn_gen.v` | `syn_code/syn_gen.vhd` |
| `ov2640/I2C_Interface.v` | `ov2640/I2C_Interface.vhd` |
| `ov2640/OV2640_Controller.v` | `ov2640/OV2640_Controller.vhd` |
| `ov2640/OV2640_Registers.v` | `ov2640/OV2640_Registers.vhd` |
| `video_frame_buffer/video_frame_buffer_tmp.v` | `templates/video_frame_buffer_instance.vhd` (instantiation fragment) |

## Excluded generated IP

The following are Gowin-generated IP implementations and are intentionally
excluded, as requested:

- `gowin_pllvr/GW_PLLVR.v`
- `gowin_pllvr/TMDS_PLLVR.v`
- `dvi_tx/dvi_tx.v`
- `hyperram_memory_interface/hyperram_memory_interface.v`
- `video_frame_buffer/video_frame_buffer.v`

The associated `.ipc` and `.mod` files are IP configuration/metadata files,
not RTL source modules.

## Verification status

The translations preserve the source structure and intended Verilog behavior,
including existing quirks and unused signals. They have **not yet been
behaviorally verified** by compiling both language versions and running
equivalent testbenches. In particular, check tool support for tri-state
`inout` behavior and the target Gowin primitive/IP component interfaces before
synthesis. No claim of bit-for-bit equivalence should be made until those
checks pass.
