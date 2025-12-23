`timescale 1ns / 1ps

// moving_avg_TB.sv
module moving_avg_TB;

    // Create the clock
    logic clk = 0;
    always #5 clk = ~clk;  // 100 MHz
    initial $timeformat(-9, 2, " ns", 20);

    // Helper debug signal to indicate when an output mismatch occurs
    logic output_mismatch;

    // Interface to connect to DUT
    dut_if m_if (clk);

    // Helpful debug signal that showns when a mismatch happens in the waveform view
    assign output_mismatch = m_if.output_mismatch;

    // Instantiate the moving average design and connect testbench interface signals
    moving_avg_top dut (
        .sys_clk(clk),
        .rst    (m_if.rst),
        .start  (m_if.start)
    );

    // Create the main test object
    test_pkg::base_test m_test;

    initial begin
        // The "force" keyword is used here to connect to internal signals in the DUT
        // This is useful for skipping modules or connecting to internal signals
        // Note that this is not synthesizable, but is fine for testbenches

        // Skip the clock_gen module, force a simulated clock
        force dut.clk = m_if.clk;
        // Skip the debouncer module, force the debounced start signal for simulation
        force dut.start_db = m_if.start;

        // Connect BRAM signals to the test interface
        force m_if.bram_addr = dut.bram_addr;
        force m_if.bram_en = dut.bram_en;
        force dut.bram_data = m_if.bram_data;

        // Connect output of moving average to test interface
        force m_if.out_data = dut.out_data;
        force m_if.out_valid = dut.out_valid;

        // Create base_test object and assign interface
        m_test = new(.test_num(1)); // run Test 1

        // Pass the interface to the test class (basically give it a reference to the interface object)
        m_test.vif = m_if;

        // Run the desired testcase
        m_test.run();

    end



endmodule
