# Gowin project

Open gc0308_hyperram_hdmi.gprj in Gowin EDA 1.9.11.03.

Target part: GW1NSR-LV4CQN48PC6/I5 (GW1NSR-4C).

The project references the immutable Sipeed IP/HDMI source snapshot and the project-local GC0308 integration RTL. The Sipeed OV2640 controller and test-pattern logic are intentionally excluded.

Before compiling:
1. Regenerate/validate ../ip/GC0308_TMDS_PLLVR.ipc for the exact device/package.
2. Confirm the generated camera XCLK divider is 16 (371.25/16 = 23.203125 MHz).
3. Confirm the Video Frame Buffer and HyperRAM IP wrappers are accepted by the installed Gowin version; regenerate if the tool reports target-device/version mismatch.
4. Keep the HyperRAM pin report and compare it with the known-good mapping in ../constraints/README.md.
