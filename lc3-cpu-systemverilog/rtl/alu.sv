// LC-3 ALU: ADD, AND, NOT, and pass-through of operand B.
module alu (
    input  logic [1:0]  op,      // 00=ADD 01=AND 10=NOT(A) 11=PASSB
    input  logic [15:0] a,
    input  logic [15:0] b,
    output logic [15:0] y
);
    always_comb begin
        unique case (op)
            2'b00:   y = a + b;
            2'b01:   y = a & b;
            2'b10:   y = ~a;
            default: y = b;
        endcase
    end
endmodule
