// Independent reference: computes each average directly from its window.
// It shares no logic with the running-sum design, so a bug in one is unlikely to
// be copied into the other.
#pragma once

#include <cstddef>
#include <cstdint>
#include <vector>

template <typename Sample>
std::vector<Sample> golden_moving_average(const std::vector<Sample>& input, std::size_t window = 8) {
    std::vector<Sample> expected;
    if (input.size() < window) {
        return expected;
    }
    for (std::size_t start = 0; start + window <= input.size(); ++start) {
        std::int64_t sum = 0;
        for (std::size_t i = 0; i < window; ++i) {
            sum += input[start + i];
        }
        // Floor division, spelled out because C++ "/" truncates toward zero.
        const auto w = static_cast<std::int64_t>(window);
        std::int64_t floored = sum / w;
        if (sum % w != 0 && sum < 0) {
            --floored;
        }
        expected.push_back(static_cast<Sample>(floored));
    }
    return expected;
}
