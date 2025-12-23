// driver.sv
// Generates stimulus: it converts high-level transation (e.g., packets, samples) into pin-level activity on the DUT while obeying 
// protocol timing and handshakes. Good drivers are configurable (seeds/constraints) and respect back-pressure.

class driver #(
    parameter int unsigned DATA_WIDTH  = 16,
    parameter int unsigned ADDR_WIDTH  = 10,
    parameter int unsigned BRAM_DEPTH  = 1 << ADDR_WIDTH,
    parameter int unsigned WINDOW_SIZE = 8
);
    virtual dut_if                  vif;
    mailbox                         driver2scoreboard_mailbox;
    data_frame                      m_transaction;

    int                             m_test_num;
    
    bit                             force_mode;

    function new(input int test_num = 0);
        m_test_num  = test_num;
        force_mode  = (test_num == 0); // default: only force in Test 0
    endfunction

    // Main test procedure.
    task run();
        $display("T=%0t [DRV] Starting driver...", $time);

        // Initialize TB drive only when forcing
        if (force_mode) begin
            vif.cb.bram_data <= '0;
        end

        // Generate a new data object
        $display("T=%0t [DRV] Creating new m_transaction object.", $time);
        m_transaction = new(.depth_i(BRAM_DEPTH), .wsize_i(WINDOW_SIZE), .test_num(m_test_num));

        // Test 1 uses the DUT BRAM. Load the exact same dataset for the scoreboard.
        if (!force_mode) begin
            $readmemh("init.mem", m_transaction.data);
            $display("T=%0t [DRV] Loaded dataset from init.mem for golden model.", $time);
        end

        m_transaction.print("[DRV]");

        // Send data object to scoreboard for checking.
        driver2scoreboard_mailbox.put(m_transaction);

        // Begin driver loop
        // Only one BRAM dataset (m_transaction) is modeled in this test.
        forever begin
            // Execute at every clock edge
            @(vif.cb);

            // In force mode, mimic a 1-cycle latency relative to bram_en
            if (force_mode && vif.cb.bram_en) begin
                // Address presented this cycle -> data available next cycle to the DUT
                vif.cb.bram_data <= m_transaction.data[vif.bram_addr];
            end
        end
    endtask
endclass