# Camera FPGA Projects

This repository contains the Gowin camera/HyperRAM implementation and related RTL projects, protocol experiments, and supporting source files.

## Repository layout

```text
camera_project/
├── gowin_cameradrive/                 # Main Gowin FPGA project
├── projects/                          # Standalone RTL projects / experiments
├── supporting_rtl/                    # Standalone/reference RTL files
├── references/
│   └── sipeed_tangnano4k/
│       ├── hdmi_720p/                 # Standalone HDMI 720p example snapshot
│       └── camera_hdmi/               # Camera-to-HDMI example snapshot
├── docs/                              # Project notes and implementation references
├── archives/                          # Packaged snapshots / ZIP archives
├── previous_versions/                 # Preserved snapshots of former branches
└── README.md
```

## Main Gowin project

The main hardware project is in `gowin_cameradrive/`. Open `gowin_cameradrive/HYPER_RAM_CONTROL.gprj` in Gowin EDA.

The project includes the camera capture path, RGB565 packing, asynchronous FIFO, HyperRAM interface IP, line readout logic, clock-generation IP, and timing/pin constraint files. Generated implementation outputs may need regeneration after source, device, constraint, or Gowin EDA version changes.

## Live GC0308 HDMI project

The live Tang Nano 4K project shows green while it configures the GC0308 and
waits for the first complete VGA RGB565 frame in HyperRAM. S2 restarts the
camera and memory session. [Board and startup guide](work/hyperram_frame_streaming/EXTERNAL_8MHZ.md) ·
[Standalone release ZIP](archives/tang_nano_4k_gc0308_key2_green_hdmi.zip)

## Synthetic camera HDMI project

The Tang Nano 4K build that streams 30 fps synthetic GC0308 video through HyperRAM
is in [work/hyperram_frame_streaming](work/hyperram_frame_streaming/README.md).
The [release ZIP](archives/tang_nano_4k_synthetic_camera_hdmi.zip) contains the
standalone Gowin project, programming file and verification log.

## HDMI reference projects

Two complete Sipeed Tang Nano 4K examples are preserved as source snapshots under `references/sipeed_tangnano4k/`:

- `hdmi_720p/`: standalone 720p HDMI video-output example. This is the first bring-up target and should be studied/tested independently with synthetic video.
- `camera_hdmi/`: camera-to-HDMI example. The upstream design targets OV2640; it is a structural reference only, not a drop-in GC0308 implementation.

Each snapshot includes source RTL, Gowin project files, IP configuration, and constraints. Generated programming files (`.fs`) and generated netlist outputs (`.vo`) are intentionally excluded. See each directory README for upstream revision and snapshot policy.

The two projects remain isolated from the active camera/HyperRAM project. Do not add all their sources to one Gowin project; inspect top-levels, clocks, IP, constraints, and duplicate design-unit names first.

## Active camera stream protocol

The main camera project has a one-way UART stream path. See the project-specific documentation for protocol, CDC/buffer assumptions, recovery instructions, and remaining hardware validation.

## Supporting RTL

`supporting_rtl/` contains standalone source files that may overlap with modules in the active project. Check entity names, ports, generics, clock assumptions, and source revision before reuse.

## Documentation and archives

- `docs/`: project notes and implementation references, including [HDMI reference notes](docs/HDMI_REFERENCES.md).
- `archives/`: packaged project snapshots.
- `previous_versions/`: source-tree snapshots of the 14 former branches, with original branch names and commit SHAs recorded in each `BRANCH_INFO.md`.

## Working rules

1. Keep project-specific generated IP and constraints with the project that uses them.
2. Treat each directory under `projects/` and `references/` as an independent project unless its local documentation says otherwise.
3. Before reusing RTL, compare interfaces and check for duplicate module/entity declarations.
4. After changing RTL or constraints, rerun synthesis, place-and-route, timing analysis, and board-level verification as appropriate.
5. The directories are ordinary snapshots, not Git submodules.

