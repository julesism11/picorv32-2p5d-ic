module memory_die #(
    parameter integer RESPONSE_LATENCY = 1
)(
    input  wire        clk,
    input  wire        resetn,

    // Die-to-die interface: inputs
    input  wire        mem_valid,
    input  wire        mem_instr,
    input  wire [31:0] mem_addr,
    input  wire [31:0] mem_wdata,
    input  wire [3:0]  mem_wstrb,

    // Die-to-die interface: outputs
    output wire        mem_ready,
    output reg  [31:0] mem_rdata
);

    // 1 KB memory: 256 words x 32 bits
    reg [31:0] memory [0:255];

    // Request registers
    reg [31:0] req_addr;
    reg [31:0] req_wdata;
    reg [3:0]  req_wstrb;

    // State machine
    localparam IDLE      = 2'd0;
    localparam WAIT_RESP = 2'd1;
    localparam RESPONSE  = 2'd2;

    reg [1:0] state;

    // RESPONSE_LATENCY must be at least 1
    localparam COUNT_W =
        (RESPONSE_LATENCY > 1) ?
        $clog2(RESPONSE_LATENCY) : 1;

    reg [COUNT_W-1:0] wait_count;

    wire addr_valid;
    assign addr_valid = (req_addr[31:10] == 22'b0);

    assign mem_ready = resetn && (state == RESPONSE);

    integer i;

    always @(posedge clk) begin
        if (!resetn) begin
            state      <= IDLE;
            wait_count <= 0;
            mem_rdata  <= 0;
            req_addr   <= 0;
            req_wdata  <= 0;
            req_wstrb  <= 0;
        end else begin

            case (state)

                IDLE: begin
                    if (mem_valid) begin
                        req_addr   <= mem_addr;
                        req_wdata  <= mem_wdata;
                        req_wstrb  <= mem_wstrb;

                        wait_count <= RESPONSE_LATENCY - 1;
                        state      <= WAIT_RESP;
                    end
                end

                WAIT_RESP: begin
                    if (wait_count == 0) begin

                        // Read operation
                        if (addr_valid && req_wstrb == 0)
                            mem_rdata <= memory[req_addr[9:2]];
                        else
                            mem_rdata <= 32'b0;

                        state <= RESPONSE;

                    end else begin
                        wait_count <= wait_count - 1'b1;
                    end
                end

                RESPONSE: begin
                    if (mem_valid) begin

                        // Byte-enable write operation
                        if (addr_valid) begin
                            for (i = 0; i < 4; i = i + 1) begin
                                if (req_wstrb[i])
                                    memory[req_addr[9:2]]
                                          [8*i +: 8]
                                        <= req_wdata[8*i +: 8];
                            end
                        end

                        state <= IDLE;
                    end
                end

                default: begin
                    state <= IDLE;
                end

            endcase
        end
    end

endmodule
