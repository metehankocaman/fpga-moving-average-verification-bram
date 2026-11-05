// Runs the model against the golden reference, then proves the checker can fail.
//
// Usage: model_check <init.mem> [trace_output_file]

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <random>
#include <string>
#include <vector>

#include "golden.hpp"
#include "simulate.hpp"

namespace {

constexpr std::size_t kDepth = 1024;

struct Result {
    std::size_t outputs = 0;
    std::size_t expected = 0;
    std::size_t mismatches = 0;
    long first_mismatch = -1;

    // Strict: the right values and the right number of them. The lab's scoreboard
    // stops after the expected count, so it can't see an extra output.
    bool values_match() const { return mismatches == 0 && outputs >= expected; }
    bool exact() const { return values_match() && outputs == expected; }
};

template <typename Sample>
Result check(const std::vector<Sample>& data, Bug bug, bool fix_extra_read) {
    const auto got = simulate(data, bug, fix_extra_read);
    const auto expected = golden_moving_average(data);

    Result r;
    r.outputs = got.size();
    r.expected = expected.size();
    const std::size_t n = got.size() < expected.size() ? got.size() : expected.size();
    for (std::size_t i = 0; i < n; ++i) {
        if (got[i] != expected[i]) {
            if (r.first_mismatch < 0) {
                r.first_mismatch = static_cast<long>(i);
            }
            ++r.mismatches;
        }
    }
    return r;
}

void print_result(const char* name, const Result& r, const char* verdict) {
    std::printf("  %-28s outputs=%zu expected=%zu mismatches=%zu first=%ld  %s\n", name, r.outputs,
                r.expected, r.mismatches, r.first_mismatch, verdict);
}

// A design that must match the golden model exactly.
template <typename Sample>
bool expect_exact(const char* name, const std::vector<Sample>& data) {
    const Result r = check(data, Bug::None, true);
    print_result(name, r, r.exact() ? "PASS" : "FAIL");
    return r.exact();
}

// A reintroduced bug that the checker must flag.
bool expect_caught(const char* name, const std::vector<std::uint16_t>& data, Bug bug) {
    const Result r = check(data, bug, true);
    print_result(name, r, r.exact() ? "NOT CAUGHT" : "CAUGHT");
    return !r.exact();
}

bool load_mem(const std::string& path, std::vector<std::uint16_t>& data) {
    std::ifstream file(path);
    if (!file) {
        return false;
    }
    std::string line;
    while (std::getline(file, line) && data.size() < kDepth) {
        if (!line.empty()) {
            data.push_back(static_cast<std::uint16_t>(std::stoul(line, nullptr, 16)));
        }
    }
    return data.size() == kDepth;
}

}  // namespace

int main(int argc, char** argv) {
    if (argc < 2) {
        std::fprintf(stderr, "usage: %s <init.mem> [trace_output_file]\n", argv[0]);
        return 2;
    }

    std::vector<std::uint16_t> lab_data;
    if (!load_mem(argv[1], lab_data)) {
        std::fprintf(stderr, "could not read %zu samples from %s\n", kDepth, argv[1]);
        return 2;
    }

    // The trace models the RTL as submitted, for comparison against simulation.
    if (argc >= 3) {
        std::FILE* trace = std::fopen(argv[2], "w");
        if (trace == nullptr) {
            std::fprintf(stderr, "could not open %s\n", argv[2]);
            return 2;
        }
        simulate(lab_data, Bug::None, false, trace);
        std::fclose(trace);
    }

    bool ok = true;

    std::puts("Lab RTL as submitted (model prediction):");
    const Result submitted = check(lab_data, Bug::None, false);
    print_result("lab init.mem", submitted,
                 submitted.exact() ? "EXACT" : "VALUES MATCH, EXTRA OUTPUT");

    std::puts("With the extra-read fix (must match exactly):");
    ok &= expect_exact("lab init.mem", lab_data);

    std::mt19937 rng(42);  // fixed seed, so every run is repeatable
    std::uniform_int_distribution<int> any16(0, 65535);

    std::vector<std::uint16_t> random_unsigned(kDepth);
    for (auto& s : random_unsigned) {
        s = static_cast<std::uint16_t>(any16(rng));
    }
    ok &= expect_exact("random unsigned", random_unsigned);
    ok &= expect_exact("all 65535", std::vector<std::uint16_t>(kDepth, 65535));

    std::vector<std::int16_t> random_signed(kDepth);
    for (auto& s : random_signed) {
        s = static_cast<std::int16_t>(any16(rng) - 32768);
    }
    ok &= expect_exact("random signed", random_signed);
    ok &= expect_exact("all -32768", std::vector<std::int16_t>(kDepth, -32768));
    ok &= expect_exact("all -1", std::vector<std::int16_t>(kDepth, -1));

    std::puts("Reintroduced bugs (the checker must catch them):");
    ok &= expect_caught("BRAM latency not gated", lab_data, Bug::NoLatencyGate);
    ok &= expect_caught("stale out_data", lab_data, Bug::StaleOutput);

    std::puts(ok ? "RESULT: PASS" : "RESULT: FAIL");
    return ok ? 0 : 1;
}
