# Series HEV: Electrical-Path Modeling and Component Sizing

ECE 51018 (Purdue, Fall 2026) final project, Track B. A series hybrid electric vehicle
(1500 kg) is modeled from the wheels back to the fuel tank, every component is checked
against a Simscape Electrical circuit, two genset controllers are compared, and the
components are sized for minimum fuel use over the EPA UDDS and HWFET cycles.

The paper is [`paper/paper.pdf`](paper/paper.pdf).

## Main results

| | |
|---|---|
| Controllers (nominal design, combined, SOC-corrected) | thermostatic 62.5 mpg, load-following 60.0 mpg |
| Grid sweep (2430 designs) and `ga` optimum | 64.25 mpg and 64.36 mpg |
| Recommended design | 85 kW motor, 58 kW genset, 292s2p NiMH (4.56 kWh), final drive 7.0, thermostatic control: 63.0 mpg |
| Highway double-conversion penalty | +8.4 % fuel on HWFET, -16.9 % on UDDS, against the same engine in ideal direct drive |

## Requirements

- MATLAB R2026a with Simulink, Simscape and Simscape Electrical
- Optimization Toolbox and Global Optimization Toolbox
- Parallel Computing Toolbox (optional; without it the sweep and the optimization run serially)

## How to run

In MATLAB, from any folder:

```matlab
run('<path>/run_all.m')
```

No editing is needed. A full run takes about 15 to 35 min. It rebuilds the Simulink models in
`models/`, then writes every table and plot to `results/`, copies the plots to `figures/`
and writes the paper figures to `paper/figs/`. The `results/` folder must exist, because
the scripts write into it without creating it.

## Folders

| Path | Contents |
|---|---|
| `run_all.m` | Runs every step in order |
| `init_params.m` | All parameters: vehicle, driveline, motor, inverter, genset, battery, controllers |
| `models/` | Road-load model and the four Simscape test circuits (PMSM, inverter, rectifier, battery) |
| `scripts/` | Component models, series-HEV simulation, controllers, sweep, optimization, plots |
| `data/` | UDDS and HWFET cycles, the EPA ALPHA map of the 2016 Honda 1.5 L engine, the HW3 road-load model |
| `results/` | Tables (`.csv`), simulation and optimization results (`.mat`) and plots (`.png`) |
| `figures/` | The same plots grouped by project step, plus model screenshots |
| `annotated/` | Model screenshots with callouts for each block |
| `paper/paper.pdf` | The IEEE conference paper |
