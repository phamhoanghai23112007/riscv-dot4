#!/bin/bash
# Synthesize one CPU configuration to the SkyWater 130 nm cell library and
# report area and the longest register-to-register logic delay.
# Usage: ./synth.sh MUL DOT4      e.g.  ./synth.sh 2 0   (baseline)
#                                       ./synth.sh 2 1   (with 1-cycle DOT4)
set -e
cd "$(dirname "$0")"
MUL=${1:-2}
DOT4=${2:-0}
LIB=sky130_fd_sc_hd__tt_025C_1v80.lib
NAME=mul${MUL}_dot4${DOT4}
mkdir -p reports

yosys -q -l reports/${NAME}.log -p "
    read_verilog ../sim/picorv32.v ../sim/dot4_unit.v ../sim/pcpi_dot4.v cpu_top.v
    chparam -set MUL ${MUL} -set DOT4 ${DOT4} cpu_top
    synth -top cpu_top -flatten
    dfflibmap -liberty ${LIB}
    abc -liberty ${LIB} -D 10000 -script +strash;dch;map,-D,10000;topo;buffer,-p;upsize,-D,10000;dnsize,-D,10000;stime,-p
    opt_clean
    tee -o reports/${NAME}_stat.txt stat -liberty ${LIB}
"

AREA=$(grep "Chip area" reports/${NAME}_stat.txt | awk '{print $NF}')
CELLS=$(grep -m1 "Number of cells" reports/${NAME}_stat.txt | awk '{print $NF}')
DELAY=$(grep -o "Delay = *[0-9.]* ps" reports/${NAME}.log | tail -1 | grep -o "[0-9.]*")
FMAX=$(python3 -c "print(f'{1e6/${DELAY}:.0f}')")
printf "MUL=%s DOT4=%s  cells=%s  area=%s um^2  logic delay=%s ps  (~%s MHz)\n" \
       "$MUL" "$DOT4" "$CELLS" "$AREA" "$DELAY" "$FMAX"
