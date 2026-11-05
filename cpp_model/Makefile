CXX ?= g++
CXXFLAGS ?= -std=c++17 -O2 -Wall -Wextra -Wpedantic -Wconversion -Iinclude -Isrc

build/model_check: src/main.cpp src/simulate.hpp include/bram.hpp include/moving_avg.hpp include/golden.hpp
	mkdir -p build
	$(CXX) $(CXXFLAGS) src/main.cpp -o $@

run: build/model_check
	./build/model_check data/init.mem build/model_trace.txt

clean:
	rm -rf build

.PHONY: run clean
