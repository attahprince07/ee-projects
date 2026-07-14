#!/usr/bin/env python3
"""Analyze the gate-drive sweep produced by gate_drive.cir.

Produces:
  waveforms.png  - Vgs / Vds / load current around one steady-state
                   turn-on event for each gate resistance
  rg_sweep.png   - Vds fall time and turn-on switching energy vs Rg
Prints a summary table of switching metrics.
"""

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

VBUS = 48.0
RUNS = [("rg_4p7.csv", 4.7), ("rg_10.csv", 10.0),
        ("rg_22.csv", 22.0), ("rg_47.csv", 47.0)]

# Steady-state turn-on gate edge (4th period, gate rises at 31 us)
T_EDGE = 31e-6
WIN = (T_EDGE - 0.2e-6, T_EDGE + 1.5e-6)


def load(fname):
    d = np.loadtxt(fname, skiprows=1)
    # columns: time, v(g), v(sw), vbus#branch (source convention: negate for load current)
    return d[:, 0], d[:, 1], d[:, 2], -d[:, 3]


def fall_time(t, v, lo_frac=0.1, hi_frac=0.9):
    """90%-to-10% fall time of v within the analysis window."""
    hi, lo = hi_frac * VBUS, lo_frac * VBUS
    below_hi = np.where(v < hi)[0]
    if len(below_hi) == 0:
        return np.nan
    i0 = below_hi[0]
    below_lo = np.where(v[i0:] < lo)[0]
    if len(below_lo) == 0:
        return np.nan
    i1 = i0 + below_lo[0]
    return t[i1] - t[i0]


def turn_on_energy(t, v, i):
    """Integrate v_ds * i_d across the turn-on transition."""
    p = v * i
    return np.trapezoid(p, t)


fig1, axes = plt.subplots(3, 1, figsize=(9, 9), sharex=True)
summary = []

for fname, rg in RUNS:
    t, vg, vsw, il = load(fname)
    m = (t >= WIN[0]) & (t <= WIN[1])
    tw, vgw, vsww, ilw = t[m], vg[m], vsw[m], il[m]
    tus = (tw - T_EDGE) * 1e9  # ns relative to gate edge

    axes[0].plot(tus, vgw, label=f"Rg = {rg} \u03a9")
    axes[1].plot(tus, vsww, label=f"Rg = {rg} \u03a9")
    axes[2].plot(tus, ilw, label=f"Rg = {rg} \u03a9")

    tf = fall_time(tw, vsww)
    e_on = turn_on_energy(tw, vsww, ilw)
    summary.append((rg, tf * 1e9, e_on * 1e6))

axes[0].set_ylabel("Vgs (V)")
axes[0].set_title("Turn-on transition vs gate resistance (steady-state period)")
axes[1].set_ylabel("Vds (V)")
axes[2].set_ylabel("Load current (A)")
axes[2].set_xlabel("Time after gate edge (ns)")
for ax in axes:
    ax.grid(alpha=0.3)
    ax.legend(fontsize=8)
fig1.tight_layout()
fig1.savefig("waveforms.png", dpi=130)

rgs = [s[0] for s in summary]
tfs = [s[1] for s in summary]
eons = [s[2] for s in summary]

fig2, ax1 = plt.subplots(figsize=(7, 4.5))
ax1.plot(rgs, tfs, "o-", color="tab:blue", label="Vds fall time")
ax1.set_xlabel("Gate resistance (\u03a9)")
ax1.set_ylabel("Vds fall time (ns)", color="tab:blue")
ax2 = ax1.twinx()
ax2.plot(rgs, eons, "s--", color="tab:red", label="Turn-on energy")
ax2.set_ylabel("Turn-on energy (\u00b5J)", color="tab:red")
ax1.set_title("Switching speed and loss vs gate resistance")
ax1.grid(alpha=0.3)
fig2.tight_layout()
fig2.savefig("rg_sweep.png", dpi=130)

print(f"{'Rg (ohm)':>9} | {'Vds fall (ns)':>14} | {'E_on (uJ)':>10}")
print("-" * 41)
for rg, tf, e in summary:
    print(f"{rg:>9.1f} | {tf:>14.1f} | {e:>10.2f}")
