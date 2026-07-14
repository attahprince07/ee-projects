// 64K x 16 synchronous memory.
// Read data appears one clock after the address is presented,
// which is what the CPU state machine is built around.
module memory #(
    parameter string INIT_FILE = ""
) (
    input  logic        clk,
    input  logic        en,
    input  logic        we,
    input  logic [15:0] addr,
    input  logic [15:0] wdata,
    output logic [15:0] rdata
);
    logic [15:0] mem [0:65535];

    initial begin
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
    end

    always_ff @(posedge clk) begin
        if (en) begin
            if (we) mem[addr] <= wdata;
            rdata <= mem[addr];
        end
    end
endmodule
