# DOT4: a custom RISC-V instruction for int8 neural-network inference

I added a custom instruction to the PicoRV32 RISC-V core to speed up a small int8 MNIST classifier, then measured the gain in cycles, area and clock frequency.

Best result: **7.2× faster per image and 16% smaller** than the baseline CPU, with identical accuracy (95.83%).

![Area vs time per image](docs/results.png)

## Results

Cycles from Icarus Verilog simulation. Area and frequency are pre-layout estimates from Yosys + ABC with the SkyWater 130 nm library (see Limitations). All configurations match the golden model bit for bit, so accuracy is 95.83% for every int8 run (float model: 95.86%).

| Configuration | Cycles / image | Area (µm²) | Fmax (MHz) | Time / image (ms) | Speedup |
| --- | --- | --- | --- | --- | --- |
| RV32I, software multiply | 2,581,495 | 83,855 | 208 | 12.41 | 0.53× |
| RV32IM, multi-cycle multiplier | 1,868,220 | 95,296 | 216 | 8.65 | 0.75× |
| **RV32IM, fast multiplier (baseline)** | 1,001,148 | 131,017 | 153 | 6.53 | 1.00× |
| Fast multiplier + DOT4 (1 cycle) | 251,618 | 143,419 | 155 | 1.63 | 4.01× |
| Fast multiplier + DOT4 (2 cycles) | 257,942 | 144,546 | 155 | 1.67 | 3.91× |
| Multi-cycle multiplier + DOT4 (1 cycle) | 254,790 | 107,683 | 179 | 1.42 | 4.59× |
| Multi-cycle multiplier + DOT4 (2 cycles) | 261,142 | 109,814 | 212 | 1.23 | 5.31× |
| **… + loop unrolled 4× (software only)** | 192,477 | 109,814 | 212 | **0.91** | **7.20×** |

## The instruction

`dot4 rd, rs1, rs2` treats each source register as four signed bytes and returns the sum of the four products. It uses the custom-0 opcode space, so a standard GCC can emit it through `.insn`. Full specification: [docs/dot4_spec.md](docs/dot4_spec.md).

The hardware is four 8×8 signed multipliers and a two-level adder tree ([sim/dot4_unit.v](sim/dot4_unit.v)), attached to the core through PicoRV32's co-processor interface (PCPI) ([sim/pcpi_dot4.v](sim/pcpi_dot4.v)).

## What I found

1. **Profile first.** On the baseline, the inner multiply-add loop took 97.8% of all cycles, so Amdahl's law put the ceiling for a 4× faster loop at about 3.75×. The measured cycle speedup was 3.98×, slightly above, because DOT4 answers in one cycle while the fast multiplier it replaces needs two.
2. **Cycles are not time.** The fast multiplier cuts cycles by 2.6× compared with RV32I, but it becomes the critical path and drops Fmax from 208 to 153 MHz, so the real gain is only 1.9×.
3. **Re-check the whole system after each change.** Once DOT4 exists, the fast multiplier is used only 32 times per image. Replacing it with the small multi-cycle multiplier makes the CPU 18% smaller and faster.
4. **Pipelining only helps on the critical path.** A 2-cycle DOT4 is slower when the fast multiplier limits Fmax, and 16% faster once DOT4 itself is the critical path.
5. **After DOT4, data movement is the bottleneck.** Only 1 of the 7 instructions in the loop is the DOT4 itself; the rest load data and run the loop. Unrolling the loop (no hardware change) removes most of the loop overhead and gives another 1.36×.

## How it was built

```
model/   PyTorch training, post-training int8 quantization, integer-only golden model, export to C
sim/     PicoRV32 system (CPU + 128 KB RAM), firmware, DOT4 hardware and testbenches
synth/   Yosys synthesis to SkyWater 130 nm, area and timing report
docs/    DOT4 specification, results plot
```

1. Train a 784-32-10 MLP in float (95.86%), quantize weights and activations to int8 (95.83%).
2. Write a golden model in NumPy using integer arithmetic only, and export weights, test images and every intermediate value to `weights.h`.
3. Run the same inference in C on PicoRV32 in simulation, check every hidden value and score against the golden model, and time each part with `rdcycle`.
4. Specify DOT4, build and unit-test the hardware (10,008 cases), attach it through PCPI, re-run and re-check.
5. Synthesize every configuration and compare area, frequency and time per image.

## Reproduce

Requirements: Python 3 with PyTorch, a RISC-V GCC (`riscv64-unknown-elf-` or `riscv-none-elf-`), Icarus Verilog, Yosys.

```bash
# 1. model (optional: sim/firmware/weights.h is already included)
cd model
python train.py && python quantize.py && python golden.py && python export_c.py
cp weights.h ../sim/firmware/

# 2. simulation
cd ../sim
iverilog -g2012 -o build/tb_dot4 tb_dot4.v dot4_unit.v && vvp -n build/tb_dot4   # unit test
FAST_MUL=1 bash run.sh inference                              # baseline
DOT4=2 CFLAGS=-DUNROLL bash run.sh inference                  # best design

# 3. synthesis (download the cell library once)
cd ../synth
curl -LO https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
bash synth.sh 2 0      # MUL DOT4: baseline
bash synth.sh 1 2      # best design
```

`run.sh` options: `MARCH=rv32i` (no multiplier), `FAST_MUL=1`, `DOT4=1|2`, `CFLAGS=-DN_RUN=20` (all 20 test images; the default is 3 because simulation is slow).

## Limitations

- Area and frequency are pre-layout: logic delay only, without wires, setup or clock-to-Q. The register file is synthesized as flip-flops instead of SRAM. Differences in Fmax below about 5% are within tool noise. The comparison between configurations is fair because all of them are measured the same way, but the absolute numbers would change after place and route.
- Cycle counts assume a memory that answers in one cycle.
- Power was not measured.

## Credits

- [PicoRV32](https://github.com/YosysHQ/picorv32) by Claire Xenia Wolf, ISC license (`sim/COPYING`). The DOT4 unit, system, firmware and scripts are my own.
- SkyWater SKY130 standard cell library, Apache 2.0, taken from OpenROAD-flow-scripts.
