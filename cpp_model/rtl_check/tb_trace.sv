`timescale 1ns / 1ps

// Runs the submitted RTL with the same stimulus as the C++ model and writes one
// trace line per clock in the same format, so the two can be compared directly.
module tb_trace;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic start = 1'b0;

    logic [9:0]  bram_addr;
    logic        bram_en;
    logic [15:0] bram_data;
    logic [15:0] out_data;
    logic        out_valid;

    mem #(.ADDR_WIDTH(10), .DATA_WIDTH(16)) bram (
        .clk(clk), .rst(rst), .addr(bram_addr), .wr_en(1'b0), .rd_en(bram_en),
        .di(16'd0), .dout(bram_data)
    );

    moving_avg #(.ADDR_WIDTH(10), .DATA_WIDTH(16), .WINDOW_SIZE(8)) dut (
        .clk(clk), .rst(rst), .start(start),
        .bram_addr(bram_addr), .bram_en(bram_en), .bram_data(bram_data),
        .out_data(out_data), .out_valid(out_valid)
    );

    integer trace;
    integer cycle;
    integer valid_count = 0;

    initial begin
        trace = $fopen("build/rtl_trace.txt", "w");
        for (cycle = 0; cycle < 3000; cycle = cycle + 1) begin
            rst   = (cycle < 10);
            start = (cycle == 15);
            #4;
            $fdisplay(trace, "%0d %0d %0d %0d %0d", cycle, bram_addr, bram_en, out_valid, out_data);
            if (out_valid === 1'b1) valid_count = valid_count + 1;
            #1 clk = 1'b1;
            #5 clk = 1'b0;
        end
        $fclose(trace);
        $display("RTL out_valid pulses: %0d", valid_count);
        $finish;
    end
endmodule
