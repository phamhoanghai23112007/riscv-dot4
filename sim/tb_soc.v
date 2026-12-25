// Minimal system: PicoRV32 + 128 KB memory + two memory-mapped "devices"
//   write to 0x1000_0000 -> print one character
//   write to 0x2000_0000 -> end simulation
`timescale 1ns/1ps

`ifndef ENABLE_MUL
`define ENABLE_MUL 1
`endif
`ifndef ENABLE_FAST_MUL
`define ENABLE_FAST_MUL 0
`endif
`ifndef WITH_DOT4
`define WITH_DOT4 0
`endif

module tb_soc;
    localparam MEM_WORDS = 32768;            // 128 KB
    localparam PUTC_ADDR = 32'h1000_0000;
    localparam EXIT_ADDR = 32'h2000_0000;

    reg clk = 0, resetn = 0;
    always #5 clk = ~clk;

    wire        mem_valid, mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr, mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;
    wire        trap;

    // co-processor (PCPI) signals between the CPU and the DOT4 unit
    wire        pcpi_valid, pcpi_wr, pcpi_wait, pcpi_ready;
    wire [31:0] pcpi_insn, pcpi_rs1, pcpi_rs2, pcpi_rd;

    picorv32 #(
        .ENABLE_MUL      (`ENABLE_MUL),
        .ENABLE_FAST_MUL (`ENABLE_FAST_MUL),
        .ENABLE_PCPI     (`WITH_DOT4 != 0),
        .ENABLE_COUNTERS (1),
        .STACKADDR       (MEM_WORDS * 4)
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
        if (`WITH_DOT4) begin : g_dot4
            pcpi_dot4 #(.PIPE(`WITH_DOT4 - 1)) dot4 (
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

    reg [31:0] mem [0:MEM_WORDS-1];
    initial $readmemh("firmware.hex", mem);

    // answer every memory request after one cycle
    always @(posedge clk) begin
        mem_ready <= 0;
        if (mem_valid && !mem_ready) begin
            mem_ready <= 1;
            if (mem_addr < MEM_WORDS * 4) begin
                mem_rdata <= mem[mem_addr >> 2];
                if (mem_wstrb[0]) mem[mem_addr >> 2][ 7: 0] <= mem_wdata[ 7: 0];
                if (mem_wstrb[1]) mem[mem_addr >> 2][15: 8] <= mem_wdata[15: 8];
                if (mem_wstrb[2]) mem[mem_addr >> 2][23:16] <= mem_wdata[23:16];
                if (mem_wstrb[3]) mem[mem_addr >> 2][31:24] <= mem_wdata[31:24];
            end else if (mem_addr == PUTC_ADDR && mem_wstrb != 0) begin
                $write("%c", mem_wdata[7:0]);
                $fflush;
            end else if (mem_addr == EXIT_ADDR && mem_wstrb != 0) begin
                $display("[tb] program finished, exit code %0d", mem_wdata);
                $finish;
            end else begin
                $display("[tb] bad access at 0x%08x", mem_addr);
                $finish;
            end
        end
    end

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("soc.vcd");
            $dumpvars(0, tb_soc);
        end
        repeat (10) @(posedge clk);
        resetn <= 1;
    end

    always @(posedge clk)
        if (resetn && trap) begin
            $display("[tb] CPU TRAP (illegal instruction or misaligned access) near pc 0x%08x", cpu.reg_pc);
            $finish;
        end

    initial begin
        #500_000_000;   // safety timeout: 50M cycles
        $display("[tb] TIMEOUT");
        $finish;
    end
endmodule
