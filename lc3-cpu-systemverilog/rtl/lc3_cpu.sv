// Multi-cycle LC-3 CPU.
//
// Implements the full user-mode LC-3 ISA:
//   ADD, AND, NOT, LD, LDR, LDI, LEA, ST, STR, STI,
//   BR, JMP/RET, JSR/JSRR, TRAP (x25 halts; other vectors
//   jump through the trap vector table).
// RTI and interrupts are not implemented.
//
// Notes:
//  - PC-relative offsets are computed against the incremented PC,
//    per the ISA definition.
//  - LEA does not set condition codes (2019 3rd-edition ISA).
//  - Memory is synchronous: an address presented in one state is
//    answered with data in the next state.
module lc3_cpu (
    input  logic        clk,
    input  logic        rst,        // synchronous, active high
    output logic [15:0] mem_addr,
    input  logic [15:0] mem_rdata,
    output logic [15:0] mem_wdata,
    output logic        mem_en,
    output logic        mem_we,
    output logic        halted
);

    // ---------------- opcodes ----------------
    localparam logic [3:0]
        OP_BR   = 4'b0000, OP_ADD  = 4'b0001, OP_LD   = 4'b0010,
        OP_ST   = 4'b0011, OP_JSR  = 4'b0100, OP_AND  = 4'b0101,
        OP_LDR  = 4'b0110, OP_STR  = 4'b0111, OP_NOT  = 4'b1001,
        OP_LDI  = 4'b1010, OP_STI  = 4'b1011, OP_JMP  = 4'b1100,
        OP_LEA  = 4'b1110, OP_TRAP = 4'b1111;

    // ---------------- state machine ----------------
    typedef enum logic [3:0] {
        S_FETCH,   // present PC to memory, PC <= PC + 1
        S_IR,      // instruction word arrives, latch into IR
        S_EX,      // decode / execute; issue memory op if needed
        S_LDWB,    // load write-back: memory data -> DR, set CC
        S_LDI2,    // pointer word arrives, latch into MAR
        S_LDI3,    // present MAR for the final load
        S_STI2,    // pointer word arrives, latch into MAR
        S_STI3,    // write SR to mem[MAR]
        S_TRAP2,   // trap vector word arrives, PC <= vector
        S_HALT
    } state_t;

    state_t state;

    // ---------------- architectural state ----------------
    logic [15:0] pc, ir, mar;
    logic        cc_n, cc_z, cc_p;

    // ---------------- instruction fields ----------------
    logic [3:0]  opcode;
    logic [2:0]  dr, sr1_f, sr2_f;
    assign opcode = ir[15:12];
    assign dr     = ir[11:9];
    assign sr1_f  = ir[8:6];
    assign sr2_f  = ir[2:0];

    logic [15:0] sext_imm5, sext_off6, sext_off9, sext_off11, zext_trap;
    assign sext_imm5  = {{11{ir[4]}},  ir[4:0]};
    assign sext_off6  = {{10{ir[5]}},  ir[5:0]};
    assign sext_off9  = {{7{ir[8]}},   ir[8:0]};
    assign sext_off11 = {{5{ir[10]}},  ir[10:0]};
    assign zext_trap  = {8'b0, ir[7:0]};

    // ---------------- register file ----------------
    logic        rf_we;
    logic [2:0]  rf_waddr, rf_raddr2;
    logic [15:0] rf_wdata, rf_rdata1, rf_rdata2;

    // Port 1 always reads the base/source register field IR[8:6].
    // Port 2 reads IR[2:0] normally, but for stores the register
    // being stored lives in IR[11:9].
    logic is_store;
    assign is_store  = (opcode == OP_ST) || (opcode == OP_STR) || (opcode == OP_STI);
    assign rf_raddr2 = is_store ? ir[11:9] : sr2_f;

    regfile u_regfile (
        .clk(clk), .we(rf_we), .waddr(rf_waddr), .wdata(rf_wdata),
        .raddr1(sr1_f), .raddr2(rf_raddr2),
        .rdata1(rf_rdata1), .rdata2(rf_rdata2)
    );

    // ---------------- ALU ----------------
    logic [1:0]  alu_op;
    logic [15:0] alu_b, alu_y;
    assign alu_b  = ir[5] ? sext_imm5 : rf_rdata2;
    assign alu_op = (opcode == OP_ADD) ? 2'b00 :
                    (opcode == OP_AND) ? 2'b01 : 2'b10; // NOT

    alu u_alu (.op(alu_op), .a(rf_rdata1), .b(alu_b), .y(alu_y));

    // ---------------- memory interface (combinational) ----------------
    always_comb begin
        mem_addr  = pc;
        mem_wdata = rf_rdata2;
        mem_en    = 1'b0;
        mem_we    = 1'b0;

        unique case (state)
            S_FETCH: begin
                mem_addr = pc;
                mem_en   = 1'b1;
            end
            S_EX: begin
                unique case (opcode)
                    OP_LD, OP_LDI, OP_STI: begin
                        mem_addr = pc + sext_off9;
                        mem_en   = 1'b1;
                        // LD/LDI/STI first access is always a read
                    end
                    OP_LDR: begin
                        mem_addr = rf_rdata1 + sext_off6;
                        mem_en   = 1'b1;
                    end
                    OP_ST: begin
                        mem_addr = pc + sext_off9;
                        mem_en   = 1'b1;
                        mem_we   = 1'b1;
                    end
                    OP_STR: begin
                        mem_addr = rf_rdata1 + sext_off6;
                        mem_en   = 1'b1;
                        mem_we   = 1'b1;
                    end
                    OP_TRAP: begin
                        if (ir[7:0] != 8'h25) begin
                            mem_addr = zext_trap;
                            mem_en   = 1'b1;
                        end
                    end
                    default: ;
                endcase
            end
            S_LDI3: begin
                mem_addr = mar;
                mem_en   = 1'b1;
            end
            S_STI3: begin
                mem_addr = mar;
                mem_en   = 1'b1;
                mem_we   = 1'b1;
            end
            default: ;
        endcase
    end

    // ---------------- register write port (combinational) ----------------
    always_comb begin
        rf_we    = 1'b0;
        rf_waddr = dr;
        rf_wdata = alu_y;

        unique case (state)
            S_EX: begin
                unique case (opcode)
                    OP_ADD, OP_AND, OP_NOT: begin
                        rf_we    = 1'b1;
                        rf_wdata = alu_y;
                    end
                    OP_LEA: begin
                        rf_we    = 1'b1;
                        rf_wdata = pc + sext_off9;
                    end
                    OP_JSR: begin
                        rf_we    = 1'b1;
                        rf_waddr = 3'd7;
                        rf_wdata = pc;
                    end
                    OP_TRAP: begin
                        if (ir[7:0] != 8'h25) begin
                            rf_we    = 1'b1;
                            rf_waddr = 3'd7;
                            rf_wdata = pc;
                        end
                    end
                    default: ;
                endcase
            end
            S_LDWB: begin
                rf_we    = 1'b1;
                rf_wdata = mem_rdata;
            end
            default: ;
        endcase
    end

    // ---------------- condition codes ----------------
    function automatic logic [2:0] nzp (input logic [15:0] v);
        if (v == 16'h0000)      nzp = 3'b010;
        else if (v[15])         nzp = 3'b100;
        else                    nzp = 3'b001;
    endfunction

    // ---------------- sequential logic ----------------
    always_ff @(posedge clk) begin
        if (rst) begin
            pc     <= 16'h3000;
            ir     <= '0;
            mar    <= '0;
            state  <= S_FETCH;
            halted <= 1'b0;
            {cc_n, cc_z, cc_p} <= 3'b010;
        end else begin
            unique case (state)
                S_FETCH: begin
                    pc    <= pc + 16'd1;
                    state <= S_IR;
                end

                S_IR: begin
                    ir    <= mem_rdata;
                    state <= S_EX;
                end

                S_EX: begin
                    state <= S_FETCH; // default: single-cycle execute
                    unique case (opcode)
                        OP_ADD, OP_AND, OP_NOT:
                            {cc_n, cc_z, cc_p} <= nzp(alu_y);

                        OP_LD, OP_LDR: state <= S_LDWB;
                        OP_LDI:        state <= S_LDI2;
                        OP_STI:        state <= S_STI2;

                        OP_BR:
                            if (|(ir[11:9] & {cc_n, cc_z, cc_p}))
                                pc <= pc + sext_off9;

                        OP_JMP: pc <= rf_rdata1;

                        OP_JSR: pc <= ir[11] ? (pc + sext_off11)
                                             : rf_rdata1;

                        OP_TRAP:
                            if (ir[7:0] == 8'h25) state <= S_HALT;
                            else                  state <= S_TRAP2;

                        default: ; // ST/STR/LEA finish in this state
                    endcase
                end

                S_LDWB: begin
                    {cc_n, cc_z, cc_p} <= nzp(mem_rdata);
                    state <= S_FETCH;
                end

                S_LDI2: begin
                    mar   <= mem_rdata;
                    state <= S_LDI3;
                end

                S_LDI3: state <= S_LDWB;

                S_STI2: begin
                    mar   <= mem_rdata;
                    state <= S_STI3;
                end

                S_STI3: state <= S_FETCH;

                S_TRAP2: begin
                    pc    <= mem_rdata;
                    state <= S_FETCH;
                end

                S_HALT: halted <= 1'b1;

                default: state <= S_FETCH;
            endcase
        end
    end

endmodule
