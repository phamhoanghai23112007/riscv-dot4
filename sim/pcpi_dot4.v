// PCPI wrapper: connects dot4_unit to PicoRV32's co-processor interface.
// When the CPU meets an instruction it does not know, it raises pcpi_valid
// and shows the instruction plus the values of rs1/rs2. If the instruction
// is DOT4 we answer with the result.
//   PIPE = 0 : answer after 1 cycle (multiply + add in the same cycle)
//   PIPE = 1 : answer after 2 cycles (products registered in between)
module pcpi_dot4 #(parameter PIPE = 0) (
    input             clk,
    input             resetn,
    input             pcpi_valid,
    input      [31:0] pcpi_insn,
    input      [31:0] pcpi_rs1,
    input      [31:0] pcpi_rs2,
    output reg        pcpi_wr,
    output reg [31:0] pcpi_rd,
    output            pcpi_wait,
    output reg        pcpi_ready
);
    // decode: opcode custom-0, funct3 = 000, funct7 = 0000000
    wire is_dot4 = pcpi_valid
                && pcpi_insn[6:0]   == 7'b0001011
                && pcpi_insn[14:12] == 3'b000
                && pcpi_insn[31:25] == 7'b0000000;

    assign pcpi_wait = 0;     // we always answer well within the CPU's 16-cycle limit

    generate
    if (PIPE == 0) begin : g_one_cycle
        wire [31:0] result;
        dot4_unit u_dot4 (.a(pcpi_rs1), .b(pcpi_rs2), .y(result));

        always @(posedge clk) begin
            pcpi_ready <= 0;
            pcpi_wr    <= 0;
            if (resetn && is_dot4 && !pcpi_ready) begin
                pcpi_rd    <= result;
                pcpi_ready <= 1;      // "done"
                pcpi_wr    <= 1;      // "write pcpi_rd into rd"
            end
        end
    end else begin : g_two_cycle
        // cycle 1: four products into registers; cycle 2: add them up
        reg signed [15:0] p0, p1, p2, p3;
        reg busy;
        wire signed [17:0] sum = p0 + p1 + p2 + p3;

        always @(posedge clk) begin
            pcpi_ready <= 0;
            pcpi_wr    <= 0;
            busy       <= 0;
            if (resetn && is_dot4 && !busy && !pcpi_ready) begin
                p0 <= $signed(pcpi_rs1[ 7: 0]) * $signed(pcpi_rs2[ 7: 0]);
                p1 <= $signed(pcpi_rs1[15: 8]) * $signed(pcpi_rs2[15: 8]);
                p2 <= $signed(pcpi_rs1[23:16]) * $signed(pcpi_rs2[23:16]);
                p3 <= $signed(pcpi_rs1[31:24]) * $signed(pcpi_rs2[31:24]);
                busy <= 1;
            end
            if (resetn && busy) begin
                pcpi_rd    <= {{14{sum[17]}}, sum};
                pcpi_ready <= 1;
                pcpi_wr    <= 1;
            end
        end
    end
    endgenerate
endmodule
