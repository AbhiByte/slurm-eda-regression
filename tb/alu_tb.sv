`timescale 1ns/1ps
module alu_tb;
    logic [7:0] a, b, expected;
    logic [1:0] op;
    wire [7:0] result;
    integer seed, i;
    logic [31:0] state;

    alu dut (.a(a), .b(b), .op(op), .result(result));

    // Repeatable stimulus across workers. Xorshift32 needs nonzero state.
    function automatic [31:0] next_word(input logic [31:0] x);
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);
        next_word = x;
    endfunction

    initial begin
        if (!$value$plusargs("SEED=%d", seed) || seed < 0)
            $fatal(1, "Provide a nonnegative +SEED=<number>");
        state = seed + 1;
        for (i = 0; i < 12; i = i + 1) begin
            state = next_word(state);
            a = state[7:0];
            b = state[15:8];
            op = i % 4;
            case (op)
                0: expected = a + b;
                1: expected = a - b;
                2: expected = a & b;
                3: expected = a ^ b;
            endcase
            #1; // Let combinational logic settle before sampling.
            if (result !== expected)
                $fatal(1, "FAIL seed=%0d vector=%0d op=%0d a=%h b=%h expected=%h actual=%h",
                       seed, i, op, a, b, expected, result);
        end
        $display("PASS seed=%0d vectors=%0d", seed, i);
        $finish;
    end
endmodule
