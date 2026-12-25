// Tiny I/O helpers for a CPU with no operating system
#ifndef IO_H
#define IO_H
#include <stdint.h>

#define PUTC_ADDR ((volatile uint32_t *)0x10000000)

static inline void putc_(char c) { *PUTC_ADDR = c; }

static inline void puts_(const char *s) { while (*s) putc_(*s++); }

// Print a signed integer without using division (PicoRV32 here has no divider)
static inline void put_dec(int32_t v) {
    static const uint32_t pow10[] = {1000000000, 100000000, 10000000, 1000000,
                                     100000, 10000, 1000, 100, 10, 1};
    uint32_t u = v < 0 ? -(uint32_t)v : (uint32_t)v;
    int started = 0;
    if (v < 0) putc_('-');
    for (int i = 0; i < 10; i++) {
        char d = '0';
        while (u >= pow10[i]) { u -= pow10[i]; d++; }
        if (d != '0' || started || i == 9) { putc_(d); started = 1; }
    }
}

// Read the CPU's cycle counter (CSR 0xC00)
static inline uint32_t rdcycle(void) {
    uint32_t c;
    asm volatile ("rdcycle %0" : "=r"(c));
    return c;
}
#endif
