#!/bin/sh
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
cd "$project_dir"
ghdl_bin=${GHDL:-ghdl}
"$ghdl_bin" -a --std=93 --workdir="$work_dir" \
    rtl/live/i2c_master_nack.vhd rtl/live/gc0308_profile.vhd rtl/live/gc0308_config.vhd \
    sim/tb_gc0308_config.vhd rtl/gc0308_dvp_capture.vhd rtl/async_fifo_32.vhd \
    rtl/hyperram_frame_writer.vhd sim/tb_dvp_capture_faults.vhd
cd "$work_dir"
"$ghdl_bin" --elab-run --std=93 tb_gc0308_config --assert-level=error "$@"
"$ghdl_bin" --elab-run --std=93 tb_dvp_capture_faults --assert-level=error -gG_REQUIRE_COMPLETE=true
