# Project-local IP configuration

- GC0308_TMDS_PLLVR.v: wrapper derived from Sipeed's TMDS PLL. Serial output remains 371.25 MHz; CLKOUTD divider is changed from 30 to 16 for 23.203125 MHz camera XCLK.
- GC0308_TMDS_PLLVR.ipc: target frequency 23.2 MHz, 1% tolerance, target device family gw1nsr4c-000.

The wrapper/configuration is a source-level proposal. Regenerate it in Gowin IP Core Generator for the exact board part and verify actual reported frequencies before hardware use. The immutable Sipeed PLL source remains unchanged under camera_hdmi_reference/.
