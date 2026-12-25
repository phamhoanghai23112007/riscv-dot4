#!/bin/bash
# Build a C program for RISC-V and run it on PicoRV32 in Icarus Verilog.
# Usage: ./run.sh hello                    (builds firmware/hello.c)
#        MARCH=rv32i ./run.sh inference    CPU without multiply instruction
#        FAST_MUL=1 ./run.sh inference     fast multiplier (the baseline)
#        DOT4=1 FAST_MUL=1 ./run.sh inference   with the DOT4 unit (1-cycle)
#        DOT4=2 FAST_MUL=1 ./run.sh inference   with the DOT4 unit (2-cycle)
set -e
cd "$(dirname "$0")"

PROG=${1:-hello}
MARCH=${MARCH:-rv32im}

# -mno-div: this PicoRV32 has no divider, so division is done in software
# find the toolchain: Homebrew/Linux name or xPack name
if command -v riscv64-unknown-elf-gcc >/dev/null; then P=riscv64-unknown-elf-
elif command -v riscv-none-elf-gcc >/dev/null; then P=riscv-none-elf-
else echo "RISC-V gcc not found"; exit 1; fi

if [ "$MARCH" = "rv32i" ]; then MUL=0; else MUL=1; fi
FAST=${FAST_MUL:-0}
DOT4=${DOT4:-0}
if [ "$DOT4" != "0" ]; then CFLAGS="$CFLAGS -DUSE_DOT4"; fi

mkdir -p build
${P}gcc -march=${MARCH}_zicsr_zicntr -mabi=ilp32 -mno-div -O2 -ffreestanding -nostdlib ${CFLAGS} \
    -T firmware/link.ld firmware/start.S firmware/${PROG}.c -lgcc -Wl,--no-warn-rwx-segments -o build/${PROG}.elf
${P}objcopy -O binary build/${PROG}.elf build/${PROG}.bin
${P}objdump -d build/${PROG}.elf > build/${PROG}.lst
python3 makehex.py build/${PROG}.bin firmware.hex

iverilog -g2012 -DENABLE_MUL=$MUL -DENABLE_FAST_MUL=$FAST -DWITH_DOT4=$DOT4 \
    -o build/sim tb_soc.v picorv32.v pcpi_dot4.v dot4_unit.v
vvp -n build/sim
