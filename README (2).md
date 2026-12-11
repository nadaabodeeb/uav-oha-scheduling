# Outage-History-Aware Scheduling for Emergency Service Continuity in Multi-UAV Base Station Networks

Simulation code and results for the ICASTI 2026 paper (manuscript ICASTI2026-CM043) by
Nada Abodeeb and Ismail Almarimi, Libyan Academy for Postgraduate Studies, Tripoli, Libya.

This is a **synthetic system-level Monte Carlo simulation**, not measured 5G NR. The proposed
scheduler (OHA) is a transparent greedy heuristic, not a learning method.

## Files

| File | Content |
|---|---|
| `UAV_Conference_V6_PaperRun.m` | Original experiments (7 policies; load, emergency-share, failure and age-weight sweeps) |
| `UAV_Conference_V7_Revision.m` | Revision experiments: PF, AoI Max-Weight, per-slot ILP benchmark, ablations A–D, failure-aware switching, reassociation-loss, window, interference, demand, term and reserve sweeps |
| `results/RESULTS_V6.txt` | Output of V6 (30 seeds) |
| `results/RESULTS_V7.txt` | Output of V7 (30 seeds) |
| `results/Main_TimeSeries_EmergencyQoS.csv` | Per-slot emergency satisfaction, main scenario |
| `UAV_V7_ILP_Check.m` | Audit run (same seeds as V7): logs the `intlinprog` exit flag of every per-slot ILP solve in the main scenario and load sweep |
| `results/ILP_CHECK.txt` | Output of the audit run: number of solver calls, proven-optimal solves and greedy fallbacks |
| `UAV_V7_RoundRobin.m` | Round-robin with association hysteresis (policy 17) run with LOF, OHA and ablation B on the V7 seeds: main scenario, load sweep and reassociation-loss settings |
| `results/RR_RESULTS.txt` | Output of the round-robin run |
| `UAV_Paper_Figures_V7.m` | Draws Figs. 1–6 of the paper from the V7 result files |
| `figures/` | Figs. 1–6 as produced by `UAV_Paper_Figures_V7.m` |

## Requirements

MATLAB R2018a or newer. Base MATLAB is enough; the per-slot ILP benchmark (policy 15 in V7)
runs only if the Optimization Toolbox (`intlinprog`) is installed and is skipped otherwise.

## How to run

Open a script in MATLAB and press Run. Results are written to `UAV_V6_RESULTS/` or
`UAV_V7_RESULTS/` in the current folder. Set `p.quick=true` for a 4-seed test run.
The full V7 run takes about 15 minutes on a laptop.

## Reproducibility

* Random seeds: scene *s* of a condition uses `rng(42000 + offset + s, 'twister')`; offsets are listed in the scripts.
  All policies see the same scenes (paired design).
* Policies 1–7 and all seeds are identical in V6 and V7, so V6 numbers are reproduced exactly by V7.
* Intervals: mean ± t(0.975, 29)·sd/√30 (V7); D95 is the mean over seeds of the per-scene 95th percentile.

## License

MIT License (see `LICENSE`).
