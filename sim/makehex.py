# Convert a raw binary into one 32-bit little-endian word per line for $readmemh
import sys

data = open(sys.argv[1], "rb").read()
data += b"\0" * (-len(data) % 4)
used = len(data)
data += b"\0" * (128 * 1024 - len(data))   # fill the whole 128 KB memory
with open(sys.argv[2], "w") as f:
    for i in range(0, len(data), 4):
        f.write(f"{int.from_bytes(data[i:i + 4], 'little'):08x}\n")
print(f"program size: {used} bytes")
