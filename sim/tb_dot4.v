// Self-checking unit test for dot4_unit: edge cases + 10,000 random inputs
`timescale 1ns/1ps
module tb_dot4;
    reg  [31:0] a, b;
    wire [31:0] y;
    integer errors = 0, tests = 0, i;

    dot4_unit dut (.a(a), .b(b), .y(y));

    // reference model, written the "obvious" way (same as dot4_ref in C)
    function integer ref_dot4(input [31:0] x, input [31:0] z);
        integer k;
        begin
            ref_dot4 = 0;
            for (k = 0; k < 4; k = k + 1)
                ref_dot4 = ref_dot4 + $signed(x[8*k +: 8]) * $signed(z[8*k +: 8]);
        end
    endfunction

    task check(input [31:0] x, input [31:0] z);
        integer expected;
        begin
            a = x; b = z; #1;
            expected = ref_dot4(x, z);
            tests = tests + 1;
            if ($signed(y) !== expected) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("FAIL a=%h b=%h : got %0d, expected %0d", x, z, $signed(y), expected);
            end
        end
    endtask

    initial begin
        // edge cases
        check(32'h00000000, 32'h12345678);   // zero
        check(32'h80808080, 32'h80808080);   // -128*-128 x4 = 65536 (largest)
        check(32'h80808080, 32'h7f7f7f7f);   // -128*127 x4 = -65024 (most negative)
        check(32'h7f7f7f7f, 32'h7f7f7f7f);   // 127*127 x4
        check(32'hffffffff, 32'h01010101);   // -1*1 x4 = -4
        check(32'hFE050302, 32'h06FF0401);   // example from the spec = -3
        check(32'h00000001, 32'h00000005);   // only byte 0 used: lane order check
        check(32'h01000000, 32'h05000000);   // only byte 3 used

        // random
        for (i = 0; i < 10000; i = i + 1)
            check($random, $random);

        if (errors == 0) $display("=== PASS: %0d tests ===", tests);
        else             $display("=== FAIL: %0d of %0d tests ===", errors, tests);
        $finish;
    end
endmodule
