# RTL source

- video_top.v: integrated top using the 27 MHz board clock, Sipeed VFB/HyperRAM/TMDS path and GC0308 DVP source.
- gc0308_camera_interface.vhd: project-local copy of the camera-interface source, extended with G_CONTINUOUS_CAPTURE (default false) and I2C component generic/debug-port cleanup.
- gc0308_camera_stream.vhd: fixed 640x480, RGB565, continuous-capture wrapper with 23.203125 MHz control/XCLK reference.
- i2c_master_nack.vhd: project-local SCCB/I2C controller copy.
- gc0308_rgb565_to_vfb.v: RGB565 byte pairing, divide-by-two camera pixel clock, small dual-clock FIFO, VSYNC control markers and end-of-line markers.

The VHDL camera interface and its I2C engine are copied into this project so the integrated source is self-contained. Do not edit the upstream source tree from this project.
