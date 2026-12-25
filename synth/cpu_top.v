// Synthesis top: PicoRV32 (+ optional DOT4 unit) exactly as used in simulation.
//   MUL  : 0 = no multiplier, 1 = multi-cycle, 2 = fast
//   DOT4 : 0 = none, 1 = 1-cycle DOT4, 2 = 2-cycle DOT4
module cpu_top #(parameter MUL = 2, parameter DOT4 = 0) (
    input             clk, resetn,
    output            trap,
    output            mem_valid, mem_instr,
    input             mem_ready,
    output     [31:0] mem_addr, mem_wdata,
    output     [3:0]  mem_wstrb,
    input      [31:0] mem_rdata
);
    wire        pcpi_valid, pcpi_wr, pcpi_wait, pcpi_ready;
    wire [31:0] pcpi_insn, pcpi_rs1, pcpi_rs2, pcpi_rd;

    picorv32 #(
        .ENABLE_MUL      (MUL == 1),
        .ENABLE_FAST_MUL (MUL == 2),
        .ENABLE_PCPI     (DOT4 != 0),
        .ENABLE_COUNTERS (1)
    ) cpu (
        .clk(clk), .resetn(resetn), .trap(trap),
        .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),
        .pcpi_valid(pcpi_valid), .pcpi_insn(pcpi_insn),
        .pcpi_rs1(pcpi_rs1), .pcpi_rs2(pcpi_rs2),
        .pcpi_wr(pcpi_wr), .pcpi_rd(pcpi_rd),
        .pcpi_wait(pcpi_wait), .pcpi_ready(pcpi_ready)
    );

    generate
        if (DOT4 != 0) begin : g_dot4
            pcpi_dot4 #(.PIPE(DOT4 - 1)) dot4 (
                .clk(clk), .resetn(resetn),
                .pcpi_valid(pcpi_valid), .pcpi_insn(pcpi_insn),
                .pcpi_rs1(pcpi_rs1), .pcpi_rs2(pcpi_rs2),
                .pcpi_wr(pcpi_wr), .pcpi_rd(pcpi_rd),
                .pcpi_wait(pcpi_wait), .pcpi_ready(pcpi_ready)
            );
        end else begin : g_no_dot4
            assign pcpi_wr = 0;
            assign pcpi_rd = 0;
            assign pcpi_wait = 0;
            assign pcpi_ready = 0;
        end
    endgenerate
endmodule
