`timescale 1ns / 1ps

module moving_avg #(
    parameter int unsigned ADDR_WIDTH  = 10,
    parameter int unsigned DATA_WIDTH  = 16,
    parameter int unsigned WINDOW_SIZE = 8
) (
    input  logic clk,
    input  logic rst,
    input  logic start,

    // BRAM read interface
    output logic [ADDR_WIDTH-1:0] bram_addr,
    output logic                  bram_en,
    input  logic [DATA_WIDTH-1:0] bram_data,

    // Output moving average stream
    output logic [DATA_WIDTH-1:0] out_data,
    output logic                  out_valid
);

    localparam int unsigned DEPTH = 1 << ADDR_WIDTH;

    typedef enum logic [1:0] {
        S_IDLE,
        S_READ,
        S_LAST
    } state_t;

    // Moving average window size
    logic [DATA_WIDTH-1:0] shift_reg[WINDOW_SIZE];

    // Track BRAM latency (data valid one cycle after enable)
    logic        bram_en_delay;

    // Running accumulator and counter
    logic [31:0] running_sum;
    logic [3:0]  sample_count;

    // FSM
    state_t state, next_state;

    // State register
    always_ff @(posedge clk) begin
        if (rst) state <= S_IDLE;
        else     state <= next_state;
    end

    // This block handles reading from BRAM, updating the running sum, and producing the output average
    always_ff @(posedge clk) begin
        // Default
        out_valid     <= 1'b0;

        // Use this delay signal to match the latency of the BRAM
        bram_en_delay <= bram_en;

        case (state)
            S_IDLE: begin
                bram_addr    <= 'd0;
                bram_en      <= 1'b0;
                running_sum  <= 32'd0;
                sample_count <= 4'd0;
                out_data     <= 'd0;
            end

            S_READ: begin
                bram_en   <= 1'b1;
                // Increment the BRAM address to read next sample
                bram_addr <= bram_addr + bram_en;

                // Only process a sample when the delayed enable indicates data is valid
                if (bram_en_delay) begin
                    // Capture new data into shift register
                    shift_reg[0] <= bram_data;
                    for (int i = WINDOW_SIZE - 1; i > 0; i = i - 1) begin
                        shift_reg[i] <= shift_reg[i-1];
                    end

                    // For the first few samples, just accumulate until we have a full window
                    if (sample_count < WINDOW_SIZE) begin
                        running_sum  <= running_sum + bram_data;
                        sample_count <= sample_count + 1;

                        // First valid average appears exactly when the window fills
                        if (sample_count == WINDOW_SIZE - 1) begin
                            out_data  <= (running_sum + bram_data) >> $clog2(WINDOW_SIZE);
                            out_valid <= 1'b1;
                        end
                    end else begin
                        // Steady-state: add new sample and subtract oldest
                        running_sum <= running_sum + bram_data - shift_reg[WINDOW_SIZE-1];
                        out_data    <= (running_sum + bram_data - shift_reg[WINDOW_SIZE-1]) >> $clog2(WINDOW_SIZE);
                        out_valid   <= 1'b1;
                    end
                end
            end

            // Due to BRAM latency, there is one final sample to accept after the last read.
            S_LAST: begin
                bram_en <= 1'b0;

                if (bram_en_delay) begin
                    // Accept the very last valid beat
                    shift_reg[0] <= bram_data;
                    for (int i = WINDOW_SIZE - 1; i > 0; i = i - 1) begin
                        shift_reg[i] <= shift_reg[i-1];
                    end

                    if (sample_count < WINDOW_SIZE) begin
                        running_sum  <= running_sum + bram_data;
                        sample_count <= sample_count + 1;

                        if (sample_count == WINDOW_SIZE - 1) begin
                            out_data  <= (running_sum + bram_data) >> $clog2(WINDOW_SIZE);
                            out_valid <= 1'b1;
                        end
                    end else begin
                        running_sum <= running_sum + bram_data - shift_reg[WINDOW_SIZE-1];
                        out_data    <= (running_sum + bram_data - shift_reg[WINDOW_SIZE-1]) >> $clog2(WINDOW_SIZE);
                        out_valid   <= 1'b1;
                    end
                end
            end

            default: begin
                bram_addr    <= 'd0;
                bram_en      <= 1'b0;
                running_sum  <= 32'd0;
                sample_count <= 4'd0;
                out_data     <= 'd0;
                out_valid    <= 1'b0;
            end
        endcase

        // Reset
        if (rst) begin
            bram_addr    <= 'd0;
            bram_en      <= 1'b0;
            running_sum  <= 32'd0;
            out_valid    <= 1'b0;
            out_data     <= 'd0;
            sample_count <= 4'd0;
        end
    end

    // Next state logic
    always_comb begin
        next_state = S_IDLE;

        case (state)
            S_IDLE: begin
                // Begin reading when start is asserted
                if (start) next_state = S_READ;
            end

            S_READ: begin
                // Keep reading until we launch the final address
                if (bram_en && (bram_addr == DEPTH - 1)) next_state = S_LAST;
                else                                     next_state = S_READ;
            end

            S_LAST: begin
                // After the last read, return to idle once the delayed enable drops
                if (bram_en_delay == 0) next_state = S_IDLE;
                else                    next_state = S_LAST;
            end

            default: next_state = S_IDLE;
        endcase
    end

endmodule