`timescale 1ns/1ps
module alu (
    input  wire [7:0] a, b,
    input  wire [1:0] op,
    output reg  [7:0] result
);
    always @* begin
        case (op)
            2'd0: result = a + b;
            2'd1: result = a - b;
            2'd2: result = a & b;
            2'd3: result = a ^ b;
            default: result = 8'hxx;
        endcase
    end
endmodule
