# 0024 — Shared HyperRAM burst scheduler RTL

Date: 2026-11-28
Branch: `feature/gc0308-hyperram-hdmi`

## Added block

Added `src/hyperram_burst_arbiter.vhd` as the single owner of the generated HyperRAM user interface.

- Accepts complete write-burst requests (8 x 32-bit words by default).
- Accepts read-burst requests and forwards the returned 8 x 32-bit beats.
- Serializes complete read and write bursts; a write is not issued while read response beats are outstanding.
- Enforces a command cooldown independently of burst completion.
- Uses weighted 2:1 read preference when both clients are continuously requesting, matching two HDMI reads per one camera write on average. A lone requester can use available slots.
- Pipelines returned read data/valid by one user clock, including a beat coincident with command acceptance (matching the defensive behavior of the existing read adapter).
- Exposes sticky error status if a read-valid beat appears outside an outstanding read transaction.

## Interface contract

- `wr_req_i` and `rd_req_i` must remain asserted until their corresponding ready output is high at a rising edge.
- Write payload word 0 is `wr_data_i(31 downto 0)`; subsequent words are packed in ascending 32-bit slices.
- One read request must return exactly `G_BURST_WORDS` valid beats.
- The arbiter holds ownership until all write beats have been presented or all read response beats have arrived.
- The 2:1 read/write grant ratio is a throughput policy, not a substitute for frame ownership.

## Important limitations

- This block is staged but not yet connected to the camera writer, frame reader or HyperRAM IP in a top-level.
- It serializes bursts and does not overlap read response data with a write. This simplifies ownership and late-response handling, but actual sustained throughput must be verified against the target frame rates.
- The existing reader adapter and writer FSM still need to be refactored to use request/ready handshakes.
- No testbench was added, per user instruction. No simulation, synthesis, P&R, timing/CDC closure or board validation has been performed.
- The generated IP's read response timing and the 21-cycle command interval must be checked on hardware.

## Next

1. Refactor the original writer to present one complete buffered burst as a request and wait for `wr_ready_o`.
2. Refactor the frame reader to use `rd_ready_o` and consume the arbiter's read-data stream.
3. Connect the arbiter's memory-side ports to the existing HyperRAM IP instance.
4. Add frame-slot base selection and safe ownership/swap logic.
