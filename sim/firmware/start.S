# Entry point: CPU starts executing at address 0
.section .text.start
.global _start
_start:
    li   sp, 0x20000          # stack at the top of 128 KB memory
    call main                 # run the C program
    li   t0, 0x20000000       # tell the testbench we are done
    sw   a0, 0(t0)            # exit code = return value of main
1:  j    1b
