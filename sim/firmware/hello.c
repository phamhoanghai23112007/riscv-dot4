// First program: print a message and measure a loop with the cycle counter
#include "io.h"

volatile int32_t total;  // volatile: every access really goes to memory,
                         // so the compiler cannot precompute the loop

int main(void) {
    puts_("Hello from RISC-V!\n");

    uint32_t t0 = rdcycle();
    for (int i = 0; i < 1000; i++)
        total = total + i;
    uint32_t t1 = rdcycle();

    puts_("total = ");  put_dec(total);      puts_("\n");
    puts_("cycles = "); put_dec(t1 - t0);  puts_("\n");
    return 0;
}
