# Simulation

Run `./sim/run.sh` with GHDL 5 or a compatible version. The tests verify the
full DVP → ingress FIFO → HyperRAM user port → egress FIFO → pixel timing
→ parallel TMDS path, and the behavior after an input frame is clipped or
skipped. Example with different reset phase and longer read response latency:

```sh
./sim/run.sh -gG_START_DELAY_US=11000 -gG_RUN_FRAMES=8 -gG_READ_DELAY=12
```

The testbench uses the vendor's BL32 command and response contract. The
Gowin physical SRAM and TMDS serializer are verified by the Gowin build.
Hardware link behavior is verified by programming the board.

## Earlier standalone SVO baseline

## 1. HDMI raster + TMDS unit simulation

Run `tb_svo_hdmi_pipeline.vhd` to test the SVO timing encoder and all three parallel TMDS encoders without HyperRAM or Gowin device primitives.

GHDL commands (from the repository root):

```sh
ghdl -a --std=08 work/hyperram_frame_streaming/hdl/svo_enc.vhd
ghdl -a --std=08 work/hyperram_frame_streaming/hdl/svo_tmds.vhd
ghdl -a --std=08 work/hyperram_frame_streaming/sim/tb_svo_hdmi_pipeline.vhd
ghdl -e --std=08 tb_svo_hdmi_pipeline
ghdl -r --std=08 tb_svo_hdmi_pipeline --assert-level=error --stop-time=20ms
```

The test drives a continuous deterministic RGB stream, then checks one complete 800×500 raster:
- 400,000 output timing tokens
- 307,200 active pixels
- 28,000 HSYNC-active tokens
- 3,200 VSYNC-active tokens
- no unknown values on the three TMDS symbol outputs after reset settling

The test deliberately stops at the 10-bit parallel TMDS boundary. It does not simulate `OSER10` or `TLVDS_OBUF`.

## 2. Full HyperRAM path

The generated Gowin `HyperRAM_Memory_Interface_Top` is a vendor IP block containing a memory controller and physical HyperRAM PHY. GHDL cannot simulate the actual device/PHY simply by compiling this top-level design. For full RTL verification, replace that IP only in the simulation file list with a behavioral model having the same user-side ports:
- `cmd/cmd_en/addr/wr_data/data_mask`
- `rd_data/rd_data_valid`
- `init_calib/clk_out`

The model should implement the configured burst length, user address convention, command spacing, write-data timing, read latency, and `clk_out = memory_clk/2`. Keep the model under `sim/`; never add it to the Gowin synthesis source list.

A full top-level GHDL run also needs simulation models for the generated PLL/CLKDIV IPs and a bypass or behavioral model for the physical HDMI output primitives. The unit test above avoids those vendor-specific dependencies while verifying the raster and TMDS logic.
