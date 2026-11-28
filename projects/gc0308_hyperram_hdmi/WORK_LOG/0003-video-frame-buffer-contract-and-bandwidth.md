# Work Log 0003 — Video Frame Buffer Contract and Bandwidth

Date: 2026-11-28  
Branch: `feature/gc0308-hyperram-hdmi`

## New authoritative references reviewed

- Gowin IPUG769-2.0, Video Frame Buffer IP User Guide.
- Gowin IPUG944-2.1E, HyperRAM Memory Interface IP User Guide.
- GalaxyCore GC0308 datasheet.

## Important new findings

### 1. Video Frame Buffer input contract

The Gowin guide specifies:
- input vertical sync is negative polarity;
- input DE must be continuous within each line; gaps within a line are unsupported;
- output valid is delayed by two clocks relative to output read-enable;
- three-frame pointer logic repeats an older frame when the output frame rate exceeds input, and overwrites an old frame when input is faster.

This changes the adapter requirement. GC0308 sends RGB565 as two 8-bit bytes per pixel. A naive 16-bit pairer at the byte PCLK creates one valid pixel every two PCLK cycles; feeding that pulse directly as VFB DE at the byte clock is invalid. VFB must receive one pixel on every cycle of a correctly phased half-rate pixel clock, or an equivalent continuous line stream. The clock-divider phase and first/last pixel alignment are now explicit verification items.

### 2. HyperRAM IP semantics and published efficiency

IPUG944-2.1E states:
- x8 DQ gives a 32-bit user data word (`4*DQ_WIDTH`);
- user clock is half the memory clock;
- read command is `cmd=0`, write command is `cmd=1`, with active-high `cmd_en`;
- user addresses are 16-bit word addresses;
- consecutive burst addresses advance by `Burst Mode/2`;
- minimum command interval at <=166 MHz is 19 user clocks for burst32 and 43 for burst128;
- published efficiency is 42% for burst32 and 74% for burst128.

Consequences:
- the GC0308 writer's burst32 address stride of 16 matches the documented address progression;
- its 21-cycle command spacing exceeds the documented 19-cycle minimum;
- the Sipeed burst128 frame-buffer configuration must remain paired with the burst128 HyperRAM controller.

### 3. First-order bandwidth

640x480 RGB565 = 614,400 bytes/frame.
- 30 fps camera input = 18.432 MB/s.
- 60 Hz display of 640x480 pixels = 36.864 MB/s.
- aggregate = 55.296 MB/s.
- 60 fps capture + 60 Hz display = 73.728 MB/s.

Using Gowin's published efficiency:
- GC project: 96 MHz x8 DDR, burst32 -> estimated 80.64 MB/s effective.
- Sipeed project: 159 MHz x8 DDR, burst128 -> estimated 235.32 MB/s effective.

The GC configuration appears plausible for 30 fps input + 60 Hz output on an average-payload model, but has limited margin if both sides demand 60 fps. The Sipeed pair has much larger nominal bandwidth margin. Neither figure is a measured board result.

### 4. GC0308 source timing caveat

The camera-interface source registers the sampled byte and byte-valid flag in the `cam_pclk` domain. A same-edge synchronous consumer sees the previous registered values. The byte-to-pixel adapter must account for this latency and must not assume combinational same-cycle sampling.

The GC0308 datasheet specifies up to 30 fps at VGA with a 24 MHz input clock. The Sipeed HDMI PLL currently drives camera XCLK at 12.5 MHz despite the source comment saying 24 MHz; the final clock plan must resolve this discrepancy.

## Architecture status

No final memory architecture is selected yet. The strongest candidate for continuous live display is the Sipeed Frame Buffer + its paired burst128 HyperRAM controller because the IP already contains input/output line buffering, frame pointer management and arbitration, and its nominal bandwidth margin is much larger. The GC0308 camera configuration and DVP capture remain the source of truth for the sensor side.

The alternative—retaining the existing GC burst32 controller—preserves the validated camera storage path, but its current line reader waits for a full line-consumption acknowledgement before fetching the next line. Its line-service schedule must be shown to meet 720p raster timing before it can be used for continuous HDMI output.

## Verification

- Official user guides and datasheet reviewed.
- Source code review of GC line reader/readout and adapter performed.
- No RTL simulation, Gowin compile, synthesis, P&R or hardware test run.
