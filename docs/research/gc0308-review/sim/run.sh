#!/bin/sh
set -eu
src=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cd "$build"
ghdl_bin=${GHDL:-ghdl}
"$ghdl_bin" -a --std=93 "$src/camera_interface.vhd"
compile() {
    "$ghdl_bin" -a --std=08 "$1" "$src/sim/tb_camera_interface.vhd"
    "$ghdl_bin" -e --std=08 tb_camera_interface
}
compile "$src/camera_interface.vhd"
for test_case in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17; do
    case "$test_case" in
        0|12|13|14|15|17)
            "$ghdl_bin" -r --std=08 tb_camera_interface -gG_CASE="$test_case" --assert-level=error ;;
        *)
            "$ghdl_bin" -r --std=08 tb_camera_interface -gG_CASE="$test_case" --assert-level=error --vcd=fault.vcd
            python3 "$src/sim/check_trace.py" "$test_case" fault.vcd ;;
    esac
done
mkdir continuous pattern
cd continuous
sed 's/C_CONTINUOUS_CAPTURE : boolean := false/C_CONTINUOUS_CAPTURE : boolean := true/' "$src/camera_interface.vhd" > camera_interface.vhd
compile camera_interface.vhd
"$ghdl_bin" -r --std=08 tb_camera_interface -gG_CASE=18 --assert-level=error
cd ../pattern
sed '/constant C_DEBUG_MODE2 /s/x"00"/x"01"/' "$src/camera_interface.vhd" > camera_interface.vhd
compile camera_interface.vhd
"$ghdl_bin" -r --std=08 tb_camera_interface -gG_CASE=19 -gG_TEST_IMAGE=true --assert-level=error
