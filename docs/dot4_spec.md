# DOT4 instruction specification

## Purpose

Speed up int8 dot products, which take 97.8% of the cycles of the MNIST benchmark on the baseline CPU (RV32IM with fast multiplier).

## Syntax

```
dot4 rd, rs1, rs2
```

## Semantics

Each source register holds four signed 8-bit values. Byte 0 is bits [7:0].

```
rd = sext(rs1[ 7: 0]) * sext(rs2[ 7: 0])
   + sext(rs1[15: 8]) * sext(rs2[15: 8])
   + sext(rs1[23:16]) * sext(rs2[23:16])
   + sext(rs1[31:24]) * sext(rs2[31:24])
```

`sext` = sign-extend the byte to 32 bits. The result is a signed 32-bit integer.

Because RISC-V is little-endian, a `lw` from address A puts the byte at A in bits [7:0]. Loading 4 consecutive int8 values with one `lw` therefore gives elements i, i+1, i+2, i+3 in bytes 0, 1, 2, 3.

## Encoding

R-type, in the custom-0 opcode space reserved by the RISC-V specification for non-standard extensions.

| Bits | 31:25 | 24:20 | 19:15 | 14:12 | 11:7 | 6:0 |
| --- | --- | --- | --- | --- | --- | --- |
| Field | funct7 | rs2 | rs1 | funct3 | rd | opcode |
| Value | 0000000 | rs2 | rs1 | 000 | rd | 0001011 |

Other funct3/funct7 values are left free for future variants (for example unsigned or int4 versions).

In C, with a standard GNU toolchain:

```c
asm volatile (".insn r 0x0B, 0, 0, %0, %1, %2" : "=r"(r) : "r"(a), "r"(b));
```

## Range

Each product is at most 128 × 128 = 16,384 in magnitude, so the sum of four is at most 65,536. The result always fits in 32 bits; no overflow is possible.

## Example

```
rs1 = 0xFE050302  -> bytes [ 2,  3,  5, -2]
rs2 = 0x06FF0401  -> bytes [ 1,  4, -1,  6]
rd  = 2*1 + 3*4 + 5*(-1) + (-2)*6 = 2 + 12 - 5 - 12 = -3
```

## Design choices

| Choice | Decision | Reason |
| --- | --- | --- |
| Accumulate into rd? | No; a separate `add` does it | R-type has only two source registers. An internal accumulator would add hidden state. |
| Signed or unsigned | Both operands signed | Weights are signed. Activations (0–127) also fit in signed int8, so one instruction serves both layers. |
| Width | 4 elements | Four int8 values fill one 32-bit register exactly. |

## Expected effect

Baseline inner loop: 7 instructions per multiply-add (`lb, lb, addi, addi, mul, add, bne`).
DOT4 inner loop: 7 instructions per 4 multiply-adds (`lw, lw, dot4, add, addi, addi, bne`).
