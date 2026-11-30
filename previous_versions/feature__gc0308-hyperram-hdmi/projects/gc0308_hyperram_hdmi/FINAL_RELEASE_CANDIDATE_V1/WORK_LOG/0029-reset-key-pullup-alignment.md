# 0029 — Reset-key pull-up alignment with Sipeed board reference

Date: 2026-11-29  
Candidate: `FINAL_RELEASE_CANDIDATE_V1`

## Finding
The Candidate top-level treats `key2_n_i` on pin 15 as an active-low reset. The CST previously set `PULL_MODE=NONE`, while Sipeed's official Tang Nano 4K key example configures the pin-15 key input with pull-up.

## Change
Changed only:
`IO_PORT "key2_n_i" IO_TYPE=LVCMOS18 PULL_MODE=UP;`

Pin assignment and reset polarity remain unchanged. This prevents the unused/released key input from being left floating when no external pull-up is guaranteed.

## Validation
Static CST text check only; actual electrical polarity and button behavior must be confirmed on the physical board.
