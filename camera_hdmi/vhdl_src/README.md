# VHDL Translation of camera_hdmi/src

This directory mirrors the synthesizable, hand-written Verilog RTL found under
`camera_hdmi/src` on branch `study/hdmi-reference-designs`.

## Translation constraints

- Preserve module/entity interfaces, signal widths, constants, reset polarity,
  clock edges, state sequencing, pipeline depth, and arithmetic sizing.
- Do not optimize, repair, or otherwise alter the source behavior.
- Keep source modules separate; do not merge hierarchy.

## Excluded sources

Gowin-generated IP cores and their generated implementation RTL are excluded:
- `gowin_pllvr/GW_PLLVR.v`
- `gowin_pllvr/TMDS_PLLVR.v`
- `dvi_tx/dvi_tx.v`
- `hyperram_memory_interface/hyperram_memory_interface.v`
- `video_frame_buffer/video_frame_buffer.v`

Their corresponding `.ipc` / `.mod` files are configuration or template
artifacts, not hand-written RTL to translate.

## Translation status

This directory is intended to contain one VHDL entity/architecture per
hand-written Verilog module. A translation is not considered behaviorally
verified until it has been analyzed with the target VHDL toolchain and compared
against the Verilog reference in simulation. No functional corrections are
made as part of translation.
