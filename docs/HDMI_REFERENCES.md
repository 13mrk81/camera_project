# HDMI implementation references

These upstream examples are retained as design references for the Tang Nano 4K HDMI output work. They are references only; their RTL, clocking, pin constraints, and Gowin project settings must be inspected before reuse.

## 1. HDMI 720p example

- Upstream repository: https://github.com/sipeed/TangNano-4K-example
- Directory: https://github.com/sipeed/TangNano-4K-example/tree/main/hdmi_720p
- Local role: reference for a standalone HDMI video-output path and its Gowin project structure.

## 2. Camera-to-HDMI example

- Upstream repository: https://github.com/sipeed/TangNano-4K-example
- Directory: https://github.com/sipeed/TangNano-4K-example/tree/main/camera_hdmi
- Local role: reference for the camera/video path connected to HDMI output. The current work will initially use synthetic pixel data instead of the camera.

## Scope and reuse notes

- The target board for these references is Tang Nano 4K.
- The initial project experiment is standalone synthetic-video output; camera capture and UART transport are outside that initial test path.
- Preserve the existing 24 MHz board reference clock as the starting clock source, but verify the example's PLL configuration and the exact pixel/serializer clock requirements before deciding whether the 24 MHz clock can directly serve as the pixel clock.
- Inspect the project files, source files, generated IP, pin constraints, and timing constraints in each upstream directory.
- Do not copy generated implementation artifacts blindly. Regenerate them with the installed Gowin EDA version and validate device/board compatibility.
- First validation target: a stable test pattern on a monitor, followed by simulation checks of video timing and the TMDS path.

## Next inspection checklist

1. Identify the top-level module and clock-generation chain in each example.
2. Identify the HDMI output pins and the Gowin-specific serializer / differential-output primitives.
3. Compare timing parameters and pixel-clock values with the intended display mode.
4. Separate the minimum standalone HDMI path from the camera-specific logic.
5. Record any reused source files and their upstream revision before integration.

## Local source snapshots

The upstream project directories are preserved under `references/sipeed_tangnano4k/` in this repository. Each local README records the upstream commit/tree and the files intentionally omitted from the source snapshot. The standalone `hdmi_720p` example is the first bring-up target; `camera_hdmi` is reserved for the subsequent camera-to-display structural study.
