// 8 x 16-bit register file for the LC-3.
// Two combinational read ports, one synchronous write port.
module regfile (
    input  logic        clk,
    input  logic        we,
    input  logic [2:0]  waddr,
    input  logic [15:0] wdata,
    input  logic [2:0]  raddr1,
    input  logic [2:0]  raddr2,
    output logic [15:0] rdata1,
    output logic [15:0] rdata2
);
    logic [15:0] regs [0:7];

    always_ff @(posedge clk) begin
        if (we) regs[waddr] <= wdata;
    end

    assign rdata1 = regs[raddr1];
    assign rdata2 = regs[raddr2];
endmodule
