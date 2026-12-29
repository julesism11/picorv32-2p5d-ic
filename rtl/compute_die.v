module compute_die (
    input  wire        clk,
    input  wire        resetn,

    // CPU status
    output wire        trap,

    // Die-to-die interface: outputs
    output wire        mem_valid,
    output wire        mem_instr,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [3:0]  mem_wstrb,

    // Die-to-die interface: inputs
    input  wire        mem_ready,
    input  wire [31:0] mem_rdata
);

    picorv32 #(
        .ENABLE_PCPI   (0),
        .ENABLE_IRQ    (0),
        .ENABLE_TRACE  (0),
        .PROGADDR_RESET(32'h00000000)
    ) u_cpu (
        .clk       (clk),
        .resetn    (resetn),
        .trap      (trap),

        // Memory interface
        .mem_valid (mem_valid),
        .mem_instr (mem_instr),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_wstrb (mem_wstrb),
        .mem_ready (mem_ready),
        .mem_rdata (mem_rdata),

        // Unused look-ahead interface
        .mem_la_read (),
        .mem_la_write(),
        .mem_la_addr (),
        .mem_la_wdata(),
        .mem_la_wstrb(),

        // Unused coprocessor interface
        .pcpi_valid(),
        .pcpi_insn (),
        .pcpi_rs1  (),
        .pcpi_rs2  (),
        .pcpi_wr   (1'b0),
        .pcpi_rd   (32'b0),
        .pcpi_wait (1'b0),
        .pcpi_ready(1'b0),

        // Unused interrupt interface
        .irq(32'b0),
        .eoi(),

        // Unused trace interface
        .trace_valid(),
        .trace_data ()
    );

endmodule
