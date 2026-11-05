#!/usr/bin/env python3
"""Compare the C++ model trace with the RTL simulation trace, cycle by cycle."""

import sys

# The RTL's registers hold unknown values until reset has been applied.
FIRST_COMPARED_CYCLE = 11


def load(path):
    with open(path, encoding="utf-8") as f:
        return [line.split() for line in f if line.strip()]


def main():
    model = load("build/model_trace.txt")
    rtl = load("build/rtl_trace.txt")

    if len(model) != len(rtl):
        print(f"FAIL: model has {len(model)} cycles, RTL has {len(rtl)}")
        return 1

    compared = 0
    for m, r in zip(model, rtl):
        if int(m[0]) < FIRST_COMPARED_CYCLE:
            continue
        compared += 1
        if m != r:
            print(f"FAIL: first difference at cycle {m[0]}")
            print(f"  model (cycle addr en valid data): {' '.join(m)}")
            print(f"  rtl   (cycle addr en valid data): {' '.join(r)}")
            return 1

    model_outputs = sum(1 for m in model if m[3] == "1")
    rtl_outputs = sum(1 for r in rtl if r[3] == "1")
    print(f"PASS: {compared} cycles identical")
    print(f"out_valid pulses: model={model_outputs} rtl={rtl_outputs}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
