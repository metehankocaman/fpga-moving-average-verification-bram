// Cycle-accurate model of the 8-point moving-average core (moving_avg.sv).
//
// Hardware updates every register at once on a clock edge, while software runs
// one line at a time. So tick() computes all next-state values from the current
// registers, then commits them together. Statement order can't change the result.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <type_traits>

// Bugs from the original lab RTL, which can be switched back on to prove that
// the checker catches them.
enum class Bug {
    None,
    NoLatencyGate,  // consume bram_data every cycle, ignoring the BRAM's latency
    StaleOutput,    // drive out_data from the old running sum, one cycle behind
};

template <typename Sample>
class MovingAvg {
public:
    static_assert(std::is_same_v<Sample, std::uint16_t> || std::is_same_v<Sample, std::int16_t>,
                  "the core is modeled for 16-bit samples");

    static constexpr unsigned kAddrWidth = 10;
    static constexpr std::size_t kDepth = std::size_t{1} << kAddrWidth;
    static constexpr std::size_t kWindow = 8;
    static constexpr unsigned kShift = 3;  // log2(kWindow)

    // 16-bit samples summed over 8 terms need 19 bits. 32 matches the RTL.
    using Sum = std::conditional_t<std::is_signed_v<Sample>, std::int32_t, std::uint32_t>;

    struct Inputs {
        bool rst = false;
        bool start = false;
        Sample bram_data{0};
    };

    struct Outputs {
        std::uint16_t bram_addr = 0;
        bool bram_en = false;
        Sample out_data{0};
        bool out_valid = false;
    };

    // fix_extra_read: the submitted RTL keeps bram_en high for one cycle after the
    // final address, by which time the address has wrapped to 0. That reads sample
    // 0 and emits a 1,018th output. Passing true stops the read one cycle earlier.
    explicit MovingAvg(Bug bug = Bug::None, bool fix_extra_read = false)
        : bug_(bug), fix_extra_read_(fix_extra_read) {}

    Outputs outputs() const {
        return {r_.bram_addr, r_.bram_en, r_.out_data, r_.out_valid};
    }

    // One clock edge.
    void tick(const Inputs& in) {
        Regs n = r_;  // registers hold their value unless assigned below

        n.out_valid = false;
        n.bram_en_delay = r_.bram_en;  // lines up with data leaving the BRAM

        switch (r_.state) {
            case State::Idle:
                n.bram_addr = 0;
                n.bram_en = false;
                n.running_sum = 0;
                n.sample_count = 0;
                n.out_data = Sample{0};
                break;

            case State::Read:
                n.bram_en = !(fix_extra_read_ && launching_last_address());
                n.bram_addr = wrap_addr(r_.bram_addr + (r_.bram_en ? 1u : 0u));
                if (r_.bram_en_delay || bug_ == Bug::NoLatencyGate) {
                    accept_sample(in.bram_data, n);
                }
                break;

            case State::Last:
                n.bram_en = false;
                if (r_.bram_en_delay || bug_ == Bug::NoLatencyGate) {
                    accept_sample(in.bram_data, n);
                }
                break;
        }

        n.state = next_state(in.start);

        if (in.rst) {
            n.state = State::Idle;
            n.bram_addr = 0;
            n.bram_en = false;
            n.running_sum = 0;
            n.out_valid = false;
            n.out_data = Sample{0};
            n.sample_count = 0;
        }

        r_ = n;  // the clock edge: everything changes together
    }

private:
    enum class State { Idle, Read, Last };

    struct Regs {
        State state = State::Idle;
        std::array<Sample, kWindow> shift_reg{};
        bool bram_en_delay = false;
        Sum running_sum = 0;
        std::uint8_t sample_count = 0;
        std::uint16_t bram_addr = 0;
        bool bram_en = false;
        Sample out_data{0};
        bool out_valid = false;
    };

    bool launching_last_address() const {
        return r_.bram_en && r_.bram_addr == kDepth - 1;
    }

    static std::uint16_t wrap_addr(unsigned addr) {
        return static_cast<std::uint16_t>(addr & (kDepth - 1));  // a 10-bit register wraps
    }

    void accept_sample(Sample data, Regs& n) const {
        n.shift_reg[0] = data;
        for (std::size_t i = kWindow - 1; i > 0; --i) {
            n.shift_reg[i] = r_.shift_reg[i - 1];
        }

        if (r_.sample_count < kWindow) {
            // Still filling the window: first output appears when it fills.
            n.running_sum = r_.running_sum + data;
            n.sample_count = r_.sample_count + 1;
            if (r_.sample_count == kWindow - 1) {
                n.out_data = average_of(n.running_sum, r_.running_sum);
                n.out_valid = true;
            }
        } else {
            // Steady state: add the newest sample and drop the oldest.
            n.running_sum = r_.running_sum + data - r_.shift_reg[kWindow - 1];
            n.out_data = average_of(n.running_sum, r_.running_sum);
            n.out_valid = true;
        }
    }

    Sample average_of(Sum new_sum, Sum old_sum) const {
        const Sum sum = bug_ == Bug::StaleOutput ? old_sum : new_sum;
        // Floors. On signed samples this relies on an arithmetic right shift,
        // which C++20 guarantees and every mainstream compiler already does.
        return static_cast<Sample>(sum >> kShift);
    }

    State next_state(bool start) const {
        switch (r_.state) {
            case State::Idle:
                return start ? State::Read : State::Idle;
            case State::Read:
                return launching_last_address() ? State::Last : State::Read;
            case State::Last:
                return r_.bram_en_delay ? State::Last : State::Idle;
        }
        return State::Idle;
    }

    Bug bug_;
    bool fix_extra_read_;
    Regs r_{};
};
