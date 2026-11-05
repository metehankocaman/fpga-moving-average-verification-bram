// Cycle-accurate model of a synchronous block RAM with one cycle of read latency.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>

template <typename Sample, std::size_t Depth = 1024>
class Bram {
public:
    void load(std::size_t addr, Sample value) { mem_[addr % Depth] = value; }

    // Clock edge: an enabled read lands in the output register, so the data is
    // visible to the reader one cycle after the address was presented.
    void tick(bool rst, bool rd_en, std::uint16_t addr) {
        if (rst) {
            q_ = Sample{0};
        } else if (rd_en) {
            q_ = mem_[addr % Depth];
        }
    }

    Sample q() const { return q_; }

private:
    std::array<Sample, Depth> mem_{};
    Sample q_{0};
};
