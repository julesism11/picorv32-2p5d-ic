module system_top #(
    parameter integer RESPONSE_LATENCY = 1
)(
    input  wire clk,
    input  wire resetn,
    output wire trap
);

    // Die-to-die interconnect signals
    wire        mem_valid;
    wire        mem_instr;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;

    wire        mem_ready;
    wire [31:0] mem_rdata;

    // Compute chiplet
    compute_die u_compute (
        .clk       (clk),
        .resetn    (resetn),
        .trap      (trap),

        .mem_valid (mem_valid),
        .mem_instr (mem_instr),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_wstrb (mem_wstrb),
        .mem_ready (mem_ready),
        .mem_rdata (mem_rdata)
    );

    // Memory chiplet
    memory_die #(
        .RESPONSE_LATENCY(RESPONSE_LATENCY)
    ) u_memory (
        .clk       (clk),
        .resetn    (resetn),

        .mem_valid (mem_valid),
        .mem_instr (mem_instr),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_wstrb (mem_wstrb),
        .mem_ready (mem_ready),
        .mem_rdata (mem_rdata)
    );

endmodule
