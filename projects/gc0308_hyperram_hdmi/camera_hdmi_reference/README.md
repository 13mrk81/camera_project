# Sipeed camera_hdmi reference

Upstream: https://github.com/sipeed/TangNano-4K-example/tree/main/camera_hdmi
Repository: https://github.com/sipeed/TangNano-4K-example
Upstream branch: main
Upstream commit: 317743fd94e22e5ff053dad86359a3561e5a2181
Upstream tree: 5782151a0d3ee26a18ff7e0e566fdbd7f4ee25af

This directory is a source snapshot for structural study of the camera-to-display path. The upstream example targets an OV2640 camera; it is not a drop-in GC0308 design.

## Snapshot policy

- Source RTL, Gowin project files, IP configuration files, pin constraints (.cst), and timing constraints (.sdc) are included.
- Generated programming files (.fs) and generated netlist outputs (.vo) are intentionally omitted; regenerate them with the matching Gowin toolchain.
- No source files have been adapted for this project. Verify the camera sensor register sequence, DVP timing, memory/frame-buffer behavior, clocks, and board pin mapping before reuse.

## Suggested study boundary

Trace the path from OV2640 configuration and DVP capture through frame buffering and the HDMI/DVI transmitter. Separate sensor-specific logic from reusable video and output logic.
