# FPGA Moving Average Filter + Functional Verification (BRAM, SV Classes)

An **8-point moving average filter** implemented in SystemVerilog, designed to read samples from **block RAM (1-cycle read latency)** and produce averaged outputs with a qualified `out_valid`. The interesting part of this project is not the arithmetic — it’s the **debug + verification workflow**: starting from a faulty reference implementation, isolating the root causes using a scoreboard and waveforms, fixing the RTL at the controller/datapath boundary, then re-validating under both **TB-driven** and **BRAM-backed** testcases.

This repo is meant to be “reviewable” by an employer: you can scan the diagrams and screenshots below, then jump into the RTL and verification components if you want to see how it was actually done.

---

## What this demonstrates

**Digital design / FPGA**
- Clean separation of **controller** (FSM) and **datapath** (shift register + running sum)
- Correct handling of **BRAM read latency**
- Correct timing of **valid** signals for pipelined data

**Verification (the real value)**
- A **self-checking** flow with a golden model (scoreboard)
- Debugging via mismatch prints that include **the exact input window + addresses**
- A verification setup that supports both:
  - **TB-driven memory behavior** (latency emulation)
  - **Synthesizable BRAM model** preloaded from `init.mem` (`$readmemh`)

---

## Design overview

### Moving-average core (datapath + control boundary)

The core maintains:
- an **8×16-bit shift register** (sliding window),
- a **32-bit running sum** (constant-time update per sample),
- `out_data = floor(sum / 8)` with `out_valid` indicating when the window is fully populated.

**Core block diagram (controller + datapath boundary highlighted):**

![Moving average core](figures/figure_q3.5.a_moving_avg_core.svg)

### Top-level integration

The top-level wraps the core with supporting blocks (clocking, start conditioning, BRAM instance). The verification flow focuses on the **BRAM-facing behavior**: address sequencing, enable alignment, and correct `out_valid` timing relative to BRAM latency.

![Top-level diagram](figures/figure_q3.5.a_top_level.svg)

---

## Control logic

The controller is a compact 3-state FSM:

- `S_IDLE` — waits for `start`
- `S_READ` — reads BRAM sequentially and generates averages after warm-up
- `S_LAST` — flushes remaining pipeline outputs before returning to idle

**FSM diagram (rendered from the project):**

![FSM diagram](figures/figure_q3.5.a_state_machine.png)

**FSM state table (for review / grading-style clarity):**

![FSM state table](figures/q35a_fsm_state_table.png)

If you prefer a “transition-focused” view, this project also includes a state transition figure:

![FSM transitions](figures/figure_q3.5.a_state_transitions.png)

---

## The bug → fix story (what I actually did)

This project started with a reference implementation that **failed the scoreboard** immediately. The mismatch logs made it clear the DUT and golden model were not even averaging the same windows.

### Pre-fix: scoreboard mismatches

A representative console excerpt (head) shows the scoreboard setup and early failures:

![Tcl head (pre-fix)](figures/figure_q3.5.c_tcl_head.png)

…and the end of the run shows the final fail banner:

![Tcl tail (pre-fix)](figures/figure_q3.5.c_tcl_tail.png)

Waveforms confirmed the symptom: `out_valid` asserted too early and the window used by the DUT didn’t line up with the addresses reported by the scoreboard.

### Root causes

**1) Address/window misalignment**  
`bram_addr` advanced even when the datapath did not consume a new sample. That means:
- scoreboard window = samples from addresses `[k ... k+7]`
- DUT internal window = something else (shift register lagged / misaligned)

**2) Premature `out_valid`**  
The DUT asserted `out_valid` before the 8-sample window was actually full, so it effectively averaged fewer than 8 samples, while the golden model always averaged 8.

### Fix: align control with datapath and BRAM timing

The post-fix alignment is captured directly in the project figure:

![Post-fix control alignment](figures/figure_q3.5.b_control_alignment.png)

Key behavior after fixes:
- `bram_addr` increments only when reads are truly happening
- `out_valid` only asserts once the window is completely filled
- running sum updates as: `sum_next = sum + new_sample - oldest_sample`

### Post-fix evidence: correctness at first output and midstream

First correct output window:

![First correct output](figures/figure_q3.5.b_first_correct.png)

A midstream snapshot (index 70) shows stable behavior continuing through the sweep:

![Midstream correctness](figures/figure_q3.5.c_midstream_70.png)

---

## Verification environment (what makes this “real”)

The verification environment is modular and reusable:
- **Interface** groups DUT-facing signals and avoids race conditions
- **Driver** applies stimulus / models BRAM behavior (depending on testcase)
- **Monitor** samples outputs only when `out_valid` is asserted
- **Scoreboard** computes the golden moving average and prints:
  - expected vs actual
  - the **exact 8 input samples**
  - the **exact BRAM address window**
  - pass/fail counters and completion banner

Two test modes are supported:

### Test 0 — TB-driven memory behavior
The driver emulates BRAM read latency while keeping direct control over `bram_data`. This is useful for fast iteration when you’re validating pure datapath/control behavior.

### Test 1 — BRAM-backed testcase (synthesizable memory model)
A synthesizable BRAM model is preloaded from `init.mem`. In this mode, the testbench releases its force on `bram_data` so the BRAM drives the data line, and the same scoreboard checks the results.

**Analog correlation (BRAM input vs averaged output):**

![Analog BRAM vs output](figures/figure_q4.3.a_analog_bram_out.png)

Zoom near the first valid output:

![BRAM first correct zoom](figures/figure_q4.3.b_first_correct_zoom.png)

Midstream zoom:

![BRAM midstream correct zoom](figures/figure_q4.3.b_midstream_correct_zoom.png)

**BRAM-backed console evidence:**

![BRAM Tcl head](figures/figure_q4.3.c_tcl_head.png)

![BRAM Tcl tail](figures/figure_q4.3.c_tcl_tail.png)

---

## C++ cycle-accurate model (added after the coursework)

[`cpp_model/`](cpp_model/) models this filter and its BRAM in C++, one clock at a time, and checks it against an independent golden model and against the RTL itself. It was written with AI assistance.

Being strict about output count exposed something the lab testbench can't see: **the submitted RTL produces a 1,018th output.** `bram_en` stays high for one cycle after the final address, by which time the address has wrapped to 0, so sample 0 is read and treated as new data. The scoreboard stops after the 1,017 expected outputs, so it never sees this. The first 1,017 outputs are correct.

Simulating the RTL confirmed this: the model and RTL match on all 2,989 cycles compared after reset. The RTL in `listings/` is left as submitted, and the model shows the fix as an option.

---

## How to review this repo quickly (in 5 minutes)

1. Look at the **core block diagram** and the **FSM diagram** (above) to understand intent.
2. Skim the **pre-fix Tcl mismatch** screenshots to see what was broken.
3. Compare **post-fix control alignment** + **first correct** waveform screenshots.
4. Check the **BRAM-backed analog plot** and the **TEST PASSED** tail screenshot.
5. If you want to inspect implementation details, read:
   - `moving_avg.sv` (datapath + control timing)
   - `scoreboard.sv` (golden model + debug prints)
   - `driver.sv` (TB-driven vs BRAM-backed behavior)
   - `mem.sv` (BRAM model using `$readmemh`)

---

## Notes

This is coursework for Carleton University (ELEC 3500), but the workflow is directly transferable: a lot of FPGA work in industry is exactly this pattern — **fix timing/validity bugs at module boundaries** and **prove correctness with a scalable verification environment**.
