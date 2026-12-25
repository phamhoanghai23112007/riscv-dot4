// DOT4 datapath: y = a0*b0 + a1*b1 + a2*b2 + a3*b3  (signed int8 lanes)
// Purely combinational: 4 multipliers side by side + a 2-level adder tree
module dot4_unit (
    input  [31:0] a,
    input  [31:0] b,
    output [31:0] y
);
    // split each register into 4 signed bytes (byte 0 = bits [7:0])
    wire signed [7:0] a0 = a[ 7: 0], a1 = a[15: 8], a2 = a[23:16], a3 = a[31:24];
    wire signed [7:0] b0 = b[ 7: 0], b1 = b[15: 8], b2 = b[23:16], b3 = b[31:24];

    // 4 products, each fits in 16 bits (largest: -128 * -128 = 16384)
    wire signed [15:0] p0 = a0 * b0;
    wire signed [15:0] p1 = a1 * b1;
    wire signed [15:0] p2 = a2 * b2;
    wire signed [15:0] p3 = a3 * b3;

    // adder tree: each level needs one more bit
    wire signed [16:0] s01 = p0 + p1;
    wire signed [16:0] s23 = p2 + p3;
    wire signed [17:0] sum = s01 + s23;

    // sign-extend to 32 bits
    assign y = {{14{sum[17]}}, sum};
endmodule
