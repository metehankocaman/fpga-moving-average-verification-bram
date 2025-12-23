`timescale 1ns / 1ps

module moving_avg_top (
    input wire sys_clk,
    input wire rst,
    input wire start
);

    parameter int unsigned ADDR_WIDTH = 10;
    parameter int unsigned DATA_WIDTH = 16;
    parameter int unsigned WINDOW_SIZE = 8;

    logic [ADDR_WIDTH-1:0] bram_addr;
    logic                  bram_en;
    logic [DATA_WIDTH-1:0] bram_data;
    logic [DATA_WIDTH-1:0] out_data;
    logic                  out_valid;
    logic                  clk;

    // Clock generator
    clk_wiz_0 clk_gen (
        .clk_in1(sys_clk),
        .reset(),
        .locked(),
        .clk_out1(clk)
    );

    // Debouncer for start signal
    logic start_db;
    debouncer btn_db (
        .clk(clk),
        .rst(rst),
        .btn_in(start),
        .btn_out(start_db)
    );

    // Memory Block RAM (BRAM) instance
    mem #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) bram (
        .clk(clk),
        .rst(rst),
        .addr(bram_addr),
        .wr_en('b0),
        .rd_en(bram_en),
        .di('d0),
        .dout(bram_data)
    );

    // Moving average core instance
    moving_avg #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .WINDOW_SIZE(WINDOW_SIZE)
    ) moving_avg_core (
        .clk  (clk),
        .rst  (rst),
        .start(start_db),

        .bram_addr(bram_addr),
        .bram_en  (bram_en),
        .bram_data(bram_data),

        .out_data (out_data),
        .out_valid(out_valid)
    );


endmodule
