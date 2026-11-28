# Sipeed hdmi_720p reference

Upstream: https://github.com/sipeed/TangNano-4K-example/tree/main/hdmi_720p
Repository: https://github.com/sipeed/TangNano-4K-example
Upstream branch: main
Upstream commit: 317743fd94e22e5ff053dad86359a3561e5a2181
Upstream tree: d09e71818ff88f5411c4a58cb6fe2b62601c715c

This directory is a source snapshot for study and the initial HDMI bring-up. It is kept separate from the active camera_project RTL.

## Snapshot policy

- Source RTL, Gowin project files, IP configuration files, pin constraints (.cst), and timing constraints (.sdc) are included.
- Generated programming files (.fs) and generated netlist outputs (.vo) are intentionally omitted; regenerate them with the matching Gowin toolchain.
- No source files have been adapted for this project. Check clocks, constraints, device selection, and Gowin version before building.

## Suggested study boundary

Treat the example as a black-box video-output subsystem first: identify its top-level ports, clock/reset assumptions, video timing and pixel interface, TMDS encoding/serialization, and physical output constraints. Do not mix it with the camera path during the first bring-up.
