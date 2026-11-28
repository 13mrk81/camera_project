#!/usr/bin/env sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
OUT="${TMPDIR:-/tmp}/gc0308_rgb565_to_vfb_tb"
iverilog -g2012 -s tb_gc0308_rgb565_to_vfb -o "$OUT" \
  "$ROOT/sim/clkdiv_model.v" \
  "$ROOT/src/gc0308_rgb565_to_vfb.v" \
  "$ROOT/sim/tb_gc0308_rgb565_to_vfb.v"
vvp "$OUT"
