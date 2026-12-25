# Post-training quantization of the 784-32-10 MLP to int8 weights / int32 biases
import numpy as np
import torch
from torchvision import datasets, transforms

sd = torch.load("mnist_fp32.pt")
W1 = sd["1.weight"].numpy()   # (32, 784)
b1 = sd["1.bias"].numpy()     # (32,)
W2 = sd["3.weight"].numpy()   # (10, 32)
b2 = sd["3.bias"].numpy()     # (10,)

QMAX = 127

# ---- 1. input scale: pixel in [0,1] -> [0,127]
s_x = 1.0 / QMAX

# ---- 2. weight scales (one per layer, symmetric)
def quant_weights(W):
    s = np.abs(W).max() / QMAX
    q = np.clip(np.round(W / s), -QMAX, QMAX).astype(np.int8)
    return q, s

W1_q, s_w1 = quant_weights(W1)
W2_q, s_w2 = quant_weights(W2)

# ---- 3. calibration: how big does the hidden layer get?
train = datasets.MNIST("data", train=True, download=True, transform=transforms.ToTensor())
X = train.data[:10000].numpy().reshape(-1, 784) / 255.0
hidden = np.maximum(X @ W1.T + b1, 0)
h_max = np.percentile(hidden, 99.99)
s_h = h_max / QMAX
clipped = (hidden > h_max).mean() * 100

# ---- 4. biases live in the accumulator's unit, stored as int32
b1_q = np.round(b1 / (s_w1 * s_x)).astype(np.int32)
b2_q = np.round(b2 / (s_w2 * s_h)).astype(np.int32)

# ---- 5. requantize multiplier M = s_w1*s_x/s_h  ~=  m / 2^k
M = s_w1 * s_x / s_h
k = int(np.floor(np.log2((2**15 - 1) / M)))   # largest k with m < 2^15
m = int(round(M * 2**k))

np.savez("quant_params.npz", W1_q=W1_q, b1_q=b1_q, W2_q=W2_q, b2_q=b2_q,
         m=m, k=k, s_x=s_x, s_w1=s_w1, s_w2=s_w2, s_h=s_h)

print(f"input  scale s_x  = {s_x:.6f}")
print(f"layer1 scale s_w1 = {s_w1:.6f}   (max |W1| = {np.abs(W1).max():.4f})")
print(f"layer2 scale s_w2 = {s_w2:.6f}   (max |W2| = {np.abs(W2).max():.4f})")
print(f"hidden scale s_h  = {s_h:.6f}   (99.99th pct = {h_max:.4f}, true max = {hidden.max():.4f}, clipped {clipped:.3f}%)")
print(f"requantize M = {M:.8f}  ->  m = {m}, k = {k}   (m/2^k = {m / 2**k:.8f}, error {abs(m / 2**k - M) / M * 100:.4f}%)")
print(f"b1_q range [{b1_q.min()}, {b1_q.max()}],  b2_q range [{b2_q.min()}, {b2_q.max()}]")
print("saved quant_params.npz")
