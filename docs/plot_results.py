# Area vs time-per-image for every CPU configuration (data from sim + synth)
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

configs = [
    # name, area (um^2), time per image (ms), has DOT4, label position (x, y)
    ("RV32I (software multiply)",       83855, 12.41, False, (86, 12.6)),
    ("Multi-cycle multiplier",          95296,  8.65, False, (97.5, 8.85)),
    ("Fast multiplier (baseline)",     131017,  6.53, False, (133, 6.75)),
    ("Fast mul + DOT4 1-cycle",        143419,  1.63, True,  (138, 3.0)),
    ("Multi-cycle mul + DOT4 1-cycle", 107683,  1.42, True,  (113, 4.4)),
    ("Multi-cycle mul + DOT4 2-cycle", 109814,  1.23, True,  (113, 3.4)),
    ("Multi-cycle mul + DOT4 2-cycle + unrolled loop", 109814, 0.91, True, (113, 0.35)),
]

fig, ax = plt.subplots(figsize=(8, 5))
for name, area, t, dot4, pos in configs:
    ax.scatter(area / 1000, t, s=60, color="#2a6fdb" if dot4 else "#9aa3ad", zorder=3)
    ax.annotate(name, (area / 1000, t), xytext=pos, fontsize=8.5,
                arrowprops=dict(arrowstyle="-", color="#888", lw=0.7) if dot4 else None)

ax.set_xlabel("Area (thousand µm², SkyWater 130 nm, pre-layout)")
ax.set_ylabel("Time per MNIST image (ms)")
ax.set_title("Every DOT4 design is faster than every design without it")
ax.set_xlim(75, 175)
ax.set_ylim(0, 13.5)
ax.grid(True, alpha=0.3, zorder=0)
for side in ("top", "right"):
    ax.spines[side].set_visible(False)
fig.tight_layout()
fig.savefig("results.png", dpi=150)
print("saved results.png")
