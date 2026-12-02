#!/bin/sh
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
cd "$project_dir"
ghdl_bin=${GHDL:-ghdl}
"$ghdl_bin" -a --std=93 --workdir="$work_dir" \
    rtl/gc0308_test_pattern.vhd rtl/gc0308_dvp_capture.vhd rtl/async_fifo_32.vhd \
    rtl/pulse_toggle_cdc.vhd rtl/frame_slot_controller.vhd \
    rtl/hyperram_frame_writer.vhd rtl/hyperram_frame_reader.vhd rtl/hyperram_burst_arbiter.vhd \
    rtl/rgb565_fifo_stream.vhd rtl/hdmi_vga_raster.vhd rtl/camera_hdmi_pipeline.vhd \
    hdl/svo_tmds.vhd sim/tb_synthetic_camera_hdmi.vhd sim/tb_dvp_capture_faults.vhd
cd "$work_dir"
"$ghdl_bin" --elab-run --std=93 tb_dvp_capture_faults --assert-level=error
"$ghdl_bin" --elab-run --std=93 tb_synthetic_camera_hdmi --assert-level=error "$@"
