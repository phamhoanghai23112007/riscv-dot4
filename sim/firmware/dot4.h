// DOT4: custom RISC-V instruction, 4-way signed int8 dot product
//   dot4 rd, rs1, rs2
//   rd = a0*b0 + a1*b1 + a2*b2 + a3*b3
//   a_i = signed byte i of rs1, b_i = signed byte i of rs2 (byte 0 = bits [7:0])
// Encoding: R-type, opcode custom-0 (0001011), funct3 = 000, funct7 = 0000000
#ifndef DOT4_H
#define DOT4_H
#include <stdint.h>

// hardware instruction (needs the DOT4 unit in the CPU)
static inline int32_t dot4_hw(uint32_t a, uint32_t b) {
    int32_t r;
    asm volatile (".insn r 0x0B, 0, 0, %0, %1, %2" : "=r"(r) : "r"(a), "r"(b));
    return r;
}

// software reference: exactly what the hardware must compute
static inline int32_t dot4_ref(uint32_t a, uint32_t b) {
    int32_t s = 0;
    for (int i = 0; i < 4; i++)
        s += (int8_t)(a >> (8 * i)) * (int8_t)(b >> (8 * i));
    return s;
}
#endif
