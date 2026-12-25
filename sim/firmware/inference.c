// int8 MLP inference on PicoRV32, checked against the golden model
//   default      : baseline, one multiply-add per loop iteration
//   -DUSE_DOT4   : hot loop uses the custom DOT4 instruction (4 per iteration)
//   -DUNROLL     : with USE_DOT4, do 4 DOT4s per loop iteration (16 multiply-adds)
#include "io.h"
#include "weights.h"
#include "dot4.h"

#ifndef N_RUN
#define N_RUN 3               // images to run (simulation is slow); max N_TEST
#endif

// cycle counters for profiling
static uint32_t cyc_dot, cyc_post, cyc_l2;

// the hot loop: one dot product of length n
#ifndef USE_DOT4
static int32_t dot(const int8_t *w, const int8_t *x, int n) {
    int32_t s = 0;
    for (int i = 0; i < n; i++)
        s += w[i] * x[i];
    return s;
}
#else
// read 4 bytes at a time (arrays are 4-byte aligned, n is a multiple of 4)
static int32_t dot(const int8_t *w, const int8_t *x, int n) {
    const uint32_t *w4 = (const uint32_t *)w;
    const uint32_t *x4 = (const uint32_t *)x;
    int32_t s = 0;
#ifdef UNROLL
    // n/4 is a multiple of 4 for both layers (196 and 8)
    for (int i = 0; i < n / 4; i += 4)
        s += dot4_hw(w4[i],     x4[i])     + dot4_hw(w4[i + 1], x4[i + 1])
           + dot4_hw(w4[i + 2], x4[i + 2]) + dot4_hw(w4[i + 3], x4[i + 3]);
#else
    for (int i = 0; i < n / 4; i++)
        s += dot4_hw(w4[i], x4[i]);
#endif
    return s;
}
#endif

// requantize one hidden neuron: ReLU, multiply by m, shift by k, clamp
static int8_t requant(int32_t acc) {
    if (acc < 0) acc = 0;
    int64_t v = ((int64_t)acc * REQ_M + (1LL << (REQ_K - 1))) >> REQ_K;
    return v > 127 ? 127 : (int8_t)v;
}

static int infer(const int8_t *x, int8_t *h, int32_t *score) {
    uint32_t t0, t1, t2;

    // layer 1: 784 -> 32
    for (int j = 0; j < N_HID; j++) {
        t0 = rdcycle();
        int32_t acc = dot(W1[j], x, N_IN);
        t1 = rdcycle();
        h[j] = requant(acc + B1[j]);
        t2 = rdcycle();
        cyc_dot += t1 - t0;
        cyc_post += t2 - t1;
    }

    // layer 2: 32 -> 10, then argmax
    t0 = rdcycle();
    int best = 0;
    for (int o = 0; o < N_OUT; o++) {
        score[o] = dot(W2[o], h, N_HID) + B2[o];
        if (score[o] > score[best]) best = o;
    }
    cyc_l2 += rdcycle() - t0;
    return best;
}

int main(void) {
    int8_t h[N_HID] __attribute__((aligned(4)));
    int32_t score[N_OUT];
    int errors = 0;

    #ifdef USE_DOT4
    puts_("MNIST int8 inference on PicoRV32 (DOT4)\n");
#else
    puts_("MNIST int8 inference on PicoRV32 (baseline)\n");
#endif
    uint32_t start = rdcycle();

    for (int t = 0; t < N_RUN; t++) {
        int pred = infer(TEST_X[t], h, score);

        // compare every intermediate value with the golden model
        for (int j = 0; j < N_HID; j++)
            if (h[j] != EXP_H[t][j]) {
                if (!errors) { puts_("  first mismatch: image "); put_dec(t);
                    puts_(" h["); put_dec(j); puts_("] got "); put_dec(h[j]);
                    puts_(" expected "); put_dec(EXP_H[t][j]); puts_("\n"); }
                errors++;
            }
        for (int o = 0; o < N_OUT; o++)
            if (score[o] != EXP_SCORE[t][o]) errors++;
        if (pred != EXP_PRED[t]) errors++;

        puts_("image "); put_dec(t); puts_(": predicted "); put_dec(pred);
        puts_(" (label "); put_dec(TEST_LABEL[t]); puts_(")\n");
    }

    uint32_t total = rdcycle() - start;
    puts_("\n");
    puts_(errors ? "FAIL: " : "PASS: "); put_dec(errors);
    puts_(" mismatches vs golden model over "); put_dec(N_RUN); puts_(" images\n");
    puts_("cycles per image   : "); put_dec(total / N_RUN); puts_("\n");
    puts_("  layer-1 dot loops: "); put_dec(cyc_dot / N_RUN); puts_("\n");
    puts_("  layer-1 requant  : "); put_dec(cyc_post / N_RUN); puts_("\n");
    puts_("  layer-2 + argmax : "); put_dec(cyc_l2 / N_RUN); puts_("\n");
    return errors;
}
