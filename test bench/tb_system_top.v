`timescale 1ns/1ps

module tb_system_top;

    parameter integer RESPONSE_LATENCY = 1;

    reg clk;
    reg resetn;
    wire trap;

    integer i;
    integer cycles = 0;
    integer instruction_fetches = 0;
    integer data_reads = 0;
    integer data_writes = 0;

    // Instantiate the multi-die system
    system_top #(
        .RESPONSE_LATENCY(RESPONSE_LATENCY)
    ) dut (
        .clk    (clk),
        .resetn (resetn),
        .trap   (trap)
    );

    // 20 MHz clock (50 ns period)
    initial clk = 0;
    always #25 clk = ~clk;

    // Monitor die-to-die transactions
    always @(posedge clk) begin
        if (resetn) begin
            cycles = cycles + 1;

            if (trap === 1'b1)
                $fatal(1, "FAIL: CPU trap detected");

            if (dut.mem_valid && dut.mem_ready) begin

                if (dut.mem_instr) begin
                    instruction_fetches =
                        instruction_fetches + 1;
                end else if (dut.mem_wstrb == 0) begin
                    data_reads = data_reads + 1;

                    $display(
                        "READ: addr=%h data=%h",
                        dut.mem_addr, dut.mem_rdata
                    );
                end else begin
                    data_writes = data_writes + 1;

                    $display(
                        "WRITE: addr=%h data=%h strobe=%h",
                        dut.mem_addr,
                        dut.mem_wdata,
                        dut.mem_wstrb
                    );
                end
            end
        end
    end

    initial begin

        // Generate waveform
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_system_top);

        resetn = 0;

        // Initialize simulation memory
        for (i = 0; i < 256; i = i + 1)
            dut.u_memory.memory[i] = 32'h00000000;

        // Load RISC-V instructions
        dut.u_memory.memory[0] = 32'h02a00093;
        dut.u_memory.memory[1] = 32'h10102023;
        dut.u_memory.memory[2] = 32'h10002103;
        dut.u_memory.memory[3] = 32'h00110113;
        dut.u_memory.memory[4] = 32'h10202223;
        dut.u_memory.memory[5] = 32'h05a00193;
        dut.u_memory.memory[6] = 32'h103000a3;
        dut.u_memory.memory[7] = 32'h10002203;
        dut.u_memory.memory[8] = 32'h10402423;
        dut.u_memory.memory[9] = 32'h0000006f;

        // Release reset after five clock cycles
        repeat (5) @(negedge clk);
        resetn = 1;

        // Wait for program completion
        repeat (2000) begin
            @(negedge clk);

            if (dut.u_memory.memory[66]
                    === 32'h00005a2a) begin

                // Check memory contents
                if (dut.u_memory.memory[64]
                        !== 32'h00005a2a)
                    $fatal(1, "FAIL: Byte write");

                if (dut.u_memory.memory[65]
                        !== 32'h0000002b)
                    $fatal(1, "FAIL: Read and increment");

                if (data_reads != 2 || data_writes != 4)
                    $fatal(1, "FAIL: Transaction count");

                $display("========================");
                $display("PASS: Multi-die simulation");
                $display("Response latency = %0d",
                         RESPONSE_LATENCY);
                $display("Clock cycles = %0d", cycles);
                $display("Instruction fetches = %0d",
                         instruction_fetches);
                $display("Data reads = %0d", data_reads);
                $display("Data writes = %0d", data_writes);
                $display("========================");

                $finish;
            end
        end

        $fatal(1, "FAIL: Simulation timeout");

    end

endmodule
