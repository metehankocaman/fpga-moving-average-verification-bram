`timescale 1ns / 1ps

module mem #(
    parameter int unsigned ADDR_WIDTH = 10,
    parameter int unsigned DATA_WIDTH = 16
) (
    input  wire                   clk,
    input  wire                   rst,
    input  wire [ADDR_WIDTH-1:0]  addr,

    input  wire                   wr_en,      // Write enable
    input  wire                   rd_en,      // Read enable
    input  wire [DATA_WIDTH-1:0]  di,
    output reg  [DATA_WIDTH-1:0]  dout        // Data output
);
    // 2^ADDR_WIDTH locations, 1-cycle synchronous read
    (* ram_style="block" *) reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

    always_ff @(posedge clk) begin
        // write path
        if (wr_en) begin
            mem[addr] <= di;
        end

        if (rst) begin
            dout <= '0;
        end else begin
            // 1-cycle read latency when rd_en is high
            if (rd_en) begin
                dout <= mem[addr];
            end
        end
    end

    // Preload from init.mem (hex)
    initial begin
        $readmemh("init.mem", mem);
    end
endmodule