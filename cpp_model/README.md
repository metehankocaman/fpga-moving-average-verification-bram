# C++ cycle-accurate model

A cycle-accurate C++ model of the 8-point moving-average filter in `../listings`, reading 16-bit samples from a block RAM with one cycle of read latency. It checks the design against an independent golden model and against the RTL itself.

## How it works

- **`Bram`:** a read lands in an output register, so data appears one `tick()` after its address.
- **`MovingAvg`:** explicit registers and a `tick()` that computes all next-state values from current ones, then commits them together, the way flip-flops update on a clock edge.
- **`golden_moving_average`:** computes each window directly, sharing no logic with the running-sum design.
- **Strict checking:** values and output count must both match. Two bugs from the original lab RTL can be switched back on to prove the checker fails when it should.

## Results

| Case | Outputs | Result |
|---|---|---|
| Submitted lab RTL, modeled | 1,018 (1,017 valid windows) | Values match, one extra output |
| With the extra-read fix, 3 unsigned and 3 signed datasets | 1,017 | Exact match |
| BRAM latency bug reintroduced | 1,020 | Caught, 1,017 mismatches |
| Stale output bug reintroduced | 1,017 | Caught, 1,017 mismatches |

**The extra output:** `bram_en` stays high for one cycle after the final address, by which time the address has wrapped to 0. That reads sample 0 and emits a 1,018th output. The lab's scoreboard stops after the expected count, so it can't see this.

**RTL comparison:** `rtl_check/` runs the RTL in Icarus Verilog with the same stimulus. The address, enable, valid and data signals match the model on all 2,989 cycles compared after reset, and both produce 1,018 outputs. The RTL in `../listings` is left as submitted, and the fix exists only as an option in the model.

## Run

```bash
make run
```

To compare against the RTL, with Icarus Verilog installed:

```bash
bash rtl_check/run.sh
```

## Limits

- Models this one block and its BRAM only. It isn't a general simulation framework.
- Signed samples are a model extension. The lab RTL is unsigned.
- Written with AI assistance.
