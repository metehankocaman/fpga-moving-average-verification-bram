// Connects the BRAM and the core, and runs them from reset until the core is idle.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

#include "bram.hpp"
#include "moving_avg.hpp"

template <typename Sample>
std::vector<Sample> simulate(const std::vector<Sample>& data, Bug bug = Bug::None,
                             bool fix_extra_read = false, std::FILE* trace = nullptr) {
    using Core = MovingAvg<Sample>;
    Bram<Sample, Core::kDepth> bram;
    for (std::size_t i = 0; i < data.size(); ++i) {
        bram.load(i, data[i]);
    }

    Core core(bug, fix_extra_read);
    std::vector<Sample> outputs;

    constexpr int kResetCycles = 10;     // same reset as the lab's base_test
    constexpr int kStartCycle = 15;      // start is high for one cycle
    constexpr int kMaxCycles = 3000;     // comfortably more than one full pass

    for (int cycle = 0; cycle < kMaxCycles; ++cycle) {
        const typename Core::Inputs in{cycle < kResetCycles, cycle == kStartCycle, bram.q()};
        const auto out = core.outputs();

        if (trace != nullptr) {
            std::fprintf(trace, "%d %u %u %u %d\n", cycle, static_cast<unsigned>(out.bram_addr),
                         out.bram_en ? 1u : 0u, out.out_valid ? 1u : 0u,
                         static_cast<int>(out.out_data));
        }
        if (out.out_valid) {
            outputs.push_back(out.out_data);
        }

        // Both blocks see the values from before this edge, like flip-flops.
        bram.tick(in.rst, out.bram_en, out.bram_addr);
        core.tick(in);
    }
    return outputs;
}
