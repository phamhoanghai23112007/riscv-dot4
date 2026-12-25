# Golden model: integer-only inference, exactly what the RISC-V CPU will compute
import numpy as np
import torch
from torchvision import datasets

p = np.load("quant_params.npz")
W1_q = p["W1_q"].astype(np.int32)   # (32, 784)
b1_q = p["b1_q"].astype(np.int32)
W2_q = p["W2_q"].astype(np.int32)   # (10, 32)
b2_q = p["b2_q"].astype(np.int32)
m, k = int(p["m"]), int(p["k"])


def quantize_input(pixels):
    """uint8 pixels 0..255 -> int8 0..127 (done once, offline)"""
    return np.round(pixels.astype(np.float64) * 127 / 255).astype(np.int32)


def infer_int(x_q):
    """x_q: (N, 784) ints in [0,127]. Returns (pred, h, acc2)."""
    acc1 = x_q @ W1_q.T + b1_q                       # int32 dot products + bias
    acc1 = np.maximum(acc1, 0)                       # ReLU
    h = (acc1.astype(np.int64) * m + (1 << (k - 1))) >> k   # requantize (int64 multiply)
    h = np.clip(h, 0, 127).astype(np.int32)          # clamp to int8 range
    acc2 = h @ W2_q.T + b2_q                         # layer 2, stays int32
    return acc2.argmax(axis=1), h, acc2


test = datasets.MNIST("data", train=False, download=True)
pixels = test.data.numpy().reshape(-1, 784)
labels = test.targets.numpy()

# float reference
sd = torch.load("mnist_fp32.pt")
W1, b1 = sd["1.weight"].numpy(), sd["1.bias"].numpy()
W2, b2 = sd["3.weight"].numpy(), sd["3.bias"].numpy()
x = pixels / 255.0
pred_fp = (np.maximum(x @ W1.T + b1, 0) @ W2.T + b2).argmax(axis=1)

# integer model
x_q = quantize_input(pixels)
pred_int, h, acc2 = infer_int(x_q)

acc_fp = (pred_fp == labels).mean() * 100
acc_int = (pred_int == labels).mean() * 100
agree = (pred_fp == pred_int).mean() * 100

print(f"float accuracy : {acc_fp:.2f}%")
print(f"int8  accuracy : {acc_int:.2f}%   (change {acc_int - acc_fp:+.2f} points)")
print(f"same prediction on {agree:.2f}% of images ({(pred_fp != pred_int).sum()} differ)")

i = 0
print(f"\nimage {i}: label {labels[i]}, predicted {pred_int[i]}")
print(f"  hidden h[0:8] = {h[i, :8].tolist()}")
print(f"  scores acc2   = {acc2[i].tolist()}")
