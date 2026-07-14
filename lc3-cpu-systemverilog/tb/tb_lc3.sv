// Self-checking testbench for the LC-3 CPU.
//
// Selects the program image with +PROG=<path> and the test id with
// +TEST=<1|2>. run.sh drives both tests and reports PASS/FAIL.
`timescale 1ns/1ps

module tb_lc3;

    logic        clk = 0;
    logic        rst;
    logic [15:0] mem_addr, mem_rdata, mem_wdata;
    logic        mem_en, mem_we, halted;

    string prog_file;
    integer test_id;
    integer errors = 0;

    lc3_cpu u_cpu (
        .clk(clk), .rst(rst),
        .mem_addr(mem_addr), .mem_rdata(mem_rdata), .mem_wdata(mem_wdata),
        .mem_en(mem_en), .mem_we(mem_we), .halted(halted)
    );

    memory u_mem (
        .clk(clk), .en(mem_en), .we(mem_we),
        .addr(mem_addr), .wdata(mem_wdata), .rdata(mem_rdata)
    );

    always #5 clk = ~clk; // 100 MHz

    task check_reg (input [2:0] r, input [15:0] expect_val);
        if (u_cpu.u_regfile.regs[r] !== expect_val) begin
            $display("FAIL: R%0d = %04h, expected %04h",
                     r, u_cpu.u_regfile.regs[r], expect_val);
            errors++;
        end
    endtask

    task check_mem (input [15:0] a, input [15:0] expect_val);
        if (u_mem.mem[a] !== expect_val) begin
            $display("FAIL: mem[%04h] = %04h, expected %04h",
                     a, u_mem.mem[a], expect_val);
            errors++;
        end
    endtask

    initial begin
        if (!$value$plusargs("PROG=%s", prog_file)) prog_file = "sw/prog1.hex";
        if (!$value$plusargs("TEST=%d", test_id))   test_id   = 1;
        $readmemh(prog_file, u_mem.mem);

        $dumpfile("waves.vcd");
        $dumpvars(0, tb_lc3);

        rst = 1;
        repeat (2) @(posedge clk);
        rst = 0;

        // Run until HALT or timeout.
        fork : run
            begin
                wait (halted);
                disable run;
            end
            begin
                repeat (5000) @(posedge clk);
                $display("FAIL: timeout, CPU never halted");
                errors++;
                disable run;
            end
        join

        @(posedge clk);

        case (test_id)
            1: begin
                // Array sum program.
                check_reg(3'd2, 16'h000F);  // sum = 15
                check_reg(3'd5, 16'hFFF1);  // -15
                check_reg(3'd1, 16'h3105);  // pointer walked past array
                check_reg(3'd3, 16'h0000);  // loop counter exhausted
                check_reg(3'd7, 16'h300B);  // return address from JSR
                check_mem(16'h3010, 16'h000F);
            end
            2: begin
                // Indirect addressing program.
                check_reg(3'd1, 16'h00AA);  // LDI result
                check_reg(3'd2, 16'h3004);  // LEA result
                check_mem(16'h3101, 16'h00AA); // STI target
            end
            default: begin
                $display("FAIL: unknown TEST id %0d", test_id);
                errors++;
            end
        endcase

        if (errors == 0) $display("PASS: test %0d, all checks passed", test_id);
        else             $display("FAIL: test %0d, %0d error(s)", test_id, errors);
        $finish;
    end

endmodule
