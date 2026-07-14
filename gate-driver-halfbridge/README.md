# MOSFET Gate-Drive Switching Study (ngspice)

A simulation study of how gate resistance shapes power-MOSFET switching behavior, built as groundwork for a physical gate-driver evaluation board. The circuit is a low-side IRF540 switching a clamped inductive load (48 V bus, 100 uH inductor with a freewheel diode) at 100 kHz, which is the canonical hard-switching test condition used in double-pulse testing.

## What the study measures

The gate resistor Rg is swept across 4.7, 10, 22, and 47 ohms, and for each value the steady-state turn-on transition is captured and analyzed:

| Rg (ohm) | Vds fall time, 90% to 10% (ns) | Turn-on energy (uJ) |
|---|---|---|
| 4.7 | 12.9 | 27.8 |
| 10 | 31.8 | 31.1 |
| 22 | 75.2 | 40.2 |
| 47 | 173.8 | 60.6 |

Two things worth internalizing from these numbers. First, fall time scales roughly linearly with Rg, because during the transition the driver is sourcing current into the gate-drain (Miller) capacitance at a rate limited by (Vdrv - Vplateau)/Rg. Second, turn-on energy grows with Rg but not linearly from zero: even at very fast switching there is a floor set by the charge that must move through the overlap of nonzero Vds and Id. The Vgs traces in `waveforms.png` show the Miller plateau clearly: the gate voltage stalls near the plateau voltage while the drain swings, and the stall widens as Rg grows.

The practical tradeoff this quantifies: small Rg means low switching loss but fast dV/dt and dI/dt (more ringing, EMI, and gate-bounce risk); large Rg is gentle but burns energy every cycle. Real designs often split turn-on and turn-off resistances to tune each edge separately.

## Files

- `sim/gate_drive.cir` - ngspice netlist: IRF540 level-3 model, fast diode clamp, pulsed gate drive, and a control block that sweeps Rg and writes waveform data
- `sim/analyze.py` - extracts the turn-on transition at t = 31 us, computes 90/10 fall times and integrates v_ds * i_d for switching energy, and produces both plots
- `sim/waveforms.png` - Vgs, Vds, and load current through the transition for all four Rg values
- `sim/rg_sweep.png` - fall time and turn-on energy vs Rg

## Reproducing

Requires ngspice and Python with numpy/matplotlib:

```sh
cd sim
ngspice -b gate_drive.cir   # writes rg_*.csv waveform data
python3 analyze.py          # prints the metrics table, writes the plots
```

The CSV files are a few MB each so they are not committed; the netlist regenerates them in seconds.

## Next steps

- Add a proper gate-driver IC model with separate source/sink paths and split Rg_on / Rg_off
- Extend to a full half-bridge with a bootstrap high-side supply and dead-time sweep
- Design the physical evaluation board in KiCAD and compare bench scope captures against these simulated transitions
