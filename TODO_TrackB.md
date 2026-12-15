# ECE 51018 Final Project — Track B (Series HEV), Solo — To-Do

**Handoff summary: `HANDOFF.md`. Requirement review (2026-12-12): `REVIEW_requirements.md`.** Sources: `lec31/HEV_Final_Project_Handout.pdf` (governs the technical requirements), `lec31/ECE_51018_Final_Project_IEEE_Guidelinesb.docx` (paper and rubric), `lec31/ProjectIntroduction_transcript.txt` (TA walkthrough), `hw/hw3/veh.slx` plus your HW3 grading feedback.

## Announcements and feedback (read first)

- **Deliverable:** an IEEE two-column conference paper (PDF), **6–8 pages including references**, plus models and scripts that **run without editing**.
- **HW3 feedback:** *"you need to decrease the step time in your simulation."* No HW3 solution was posted. The feedback table (P4) is the reference. See section A for what it actually reveals.
- **TA (project video):**
  - The Honda L15B7 engine map may be used.
  - **The battery cell layout and C-rate limit are optional if you're short on time.**
  - The "series HEV converts energy twice on the highway" question is an example, not required. A working series model suffices.
  - Validate components "in electrical circuit… in Simscape" ("real-life components, not something done in MATLAB code").
- **Handout typo:** the Track B task list restarts at 1 after step 7. Those are steps **8** (global optimization) and **9** (recommendation).
- **Originality:** every plot and number in the paper must come from your own simulations. Published maps and datasheets are allowed as cited *inputs*.
- **Due date (Lecture 38): project submission Monday, December 14.**

## Decisions

| # | Decision | Status |
|---|---|---|
| D1 | Modeling approach: quasi-static map-based vs. Simscape physical | **Hybrid** (2026-11-28): map-based MATLAB functions in `scripts/` for the cycles, sweep and optimizer (fast); **Simscape Electrical benches are required** to validate each component (TA: "validate each component alone… in electrical circuit, done in Simscape"). |
| D2 | Performance targets | **0–60 mph ≤ 9 s; 100 km/h on a 5° grade; 130 km/h max sustained speed (genset alone)** |
| D3 | Driveline (nominal) | **P6 values: G = 8, r = 0.30 m.** G is still a design variable in the sweep. |
| D4 | Optimizer toolbox | Licensed but **not installed**. See section C. |
| D5 | Team | **Solo** |

Rough wheel power at the D2 targets: 5° at 100 km/h → F ≈ 1.77 kN, **P ≈ 49 kW**; 130 km/h flat → F ≈ 0.72 kN, **P ≈ 26 kW** (sizes the genset); 0–60 in 9 s → **≈ 60–80 kW** peak (sizes the motor). With G = 8 and r = 0.30: ω_motor = 26.7·v, so 130 km/h → 963 rad/s ≈ 9 200 rpm.

---

## A. What the HW3 feedback means (checked)

I recomputed wheel power from `hw/hw2/udds.csv` and `hwfet.csv` with the HW3 equations:

| Case | UDDS braking E | HWFET braking E | UDDS peak P | HWFET peak P |
|---|---|---|---|---|
| **TA's table** | **0.566 kWh** | **0.173 kWh** | — | — |
| Flat, Δt = 1 s (backward difference) | 0.566 | 0.173 | 33.8 kW | 27.6 kW |
| Flat, Δt = 0.01 s (interpolated) | 0.616 | 0.178 | 33.8 kW | 27.6 kW |
| **α = −2°, Δt = 1 s (your submission)** | **1.344** | **0.861** | 26.1 kW | 19.4 kW |

- **Your P3/P4 numbers came from a 2° downhill run.** In `veh.slx`, the HW3 Step 9 constant `Constant1 = -2` is still wired into the F_trac Sum (`|++++`). That's why the braking energy was 2.4× (UDDS) and 5× (HWFET) too high and the peak power too low (22 kW vs. ≈ 34 kW).
- The step time changes braking energy by only ~3–9 %. Still reduce it, as the TA asked: the battery and controller dynamics need it.
- **Use the flat, Δt = 1 s values above as the validation targets for the project's wheel-power signal.**

## B. D1 — what to study (lecture notes are in `lecN/`, book = Mi & Masrur, 3rd ed., in the course root)

| Topic | Lectures | Book | MATLAB docs (run `doc "<name>"`) |
|---|---|---|---|
| Series HEV architecture, why the engine is "freed" | L2 (Architectures → Series HEV), L3 (Architectures in production; *What the controller is minimizing*: fuel-rate optimization), L6 Part II (§3.5) | §3.5 p. 76, §3.4 EV component sizing p. 73 | — |
| Backward vs. forward-facing models; quasi-static vs. physics-based; **step size and integration** | L5–L6 Part I (vehicle as a dynamic system in Simulink, driver loop) | **Ch. 14** p. 423: §14.2 fundamentals, §14.5 physics-based, §14.7 numerical integration | Simulink "Solver" config pages |
| Motor efficiency map, torque–speed envelope, base speed, field weakening | L21 (`ECE51018_Chapter10b.pdf`), L24 (torque–speed envelope, max power/torque from maps), L27 (IM vs. PMSM efficiency maps) | §10.3 PM drives p. 301, §10.6 design and sizing of traction motors p. 326 | `Motor & Drive (System Level)` (Simscape Electrical, map-based motor plus drive), `PMSM` |
| PMSM in generator mode | L26 (operating modes: motor/generator, Fig. 10.28), L27 (PMSM equivalent circuit) | §10.3 | `PMSM` |
| Inverter conduction and switching losses vs. load | L24 (where switching loss comes from; f_sw), L25 (inverter leg, switching transients), **L29 Problem 3 (PMSM drive with inverter conduction losses)**, L18 (PWM, three-phase drive) | §9.6 VSI p. 246, §9.11 modeling of HEV PE p. 267, §9.14 thermal | `Converter (Three-Phase)`, `Average-Value Inverter (Three-Phase)`, `N-Channel IGBT` |
| Rectifier (generator → DC bus) | L12 Part II, **L13 Part V (three-phase rectifier)** | §9.3 p. 232 | `Rectifier (Three-Phase)` |
| Battery: capacity, C-rate, OCV, R_int, Coulomb counting | L10 Part I (sizing for power **and** energy, Ex. 5.1), **L31** (capacity, energy, C-rate, Coulomb counting), L32 (DoD, Ah efficiency), L33 (Ch. 12 models), **L34 (SOC-driven battery model in Simulink, Fig. 12.10–12.11)** | §11.2 p. 346, §11.5 circuit models p. 367, Ch. 12 p. 381 | `Battery (Table-Based)`, `Battery Equivalent Circuit` |
| Engine BSFC map, best-efficiency line | L3 (fuel-rate minimization), HW5 Honda map package (`hw/hw5/3- … ALPHA Generation Process.html`) | §3.5–3.6 | `2-D Lookup Table` |
| Thermostatic vs. load-following genset control | (not lectured; L31 project slides only) | **§15.5 Series HEV design optimization example p. 463**, §5.5 power management p. 139 | `Stateflow` (optional) or `Relay` block for hysteresis |
| Grid sweep and global optimization | (not lectured) | **Ch. 15** p. 445: §15.2 global optimization algorithms, §15.3 model-in-the-loop optimization, **§15.5 series HEV example** | `ga`, `particleswarm`, `surrogateopt`, `patternsearch` |
| Simulink/Simscape basics | `SIMULINK/Intro_SIMULINK.mov` | — | Simscape "Essential Steps for Constructing a Physical Model" |

**Book §15.5 is essentially Track B.** Read it first to see how they set up the series HEV optimization.

## C. D4 — how to check and install the toolboxes

**Status (2026-11-28): done.** Optimization and Global Optimization Toolbox are installed with MathWorks' command-line `mpm` (the Add-On Installer couldn't connect). `ga`, `fmincon`, `particleswarm`, `surrogateopt` and `patternsearch` are all found, and the `ga`/`fmincon` test problems solved correctly. **Powertrain Blockset was removed** (2026-11-28; files went to the Recycle Bin, `pathdef.m` backed up as `pathdef.m.before_powertrain_removal.bak`). Parallel Computing is **partially** written from an install I stopped early (slow Wi-Fi). `parfor` works with 8 workers, but MathWorks' installer doesn't register it. To finish it properly on a fast connection, run this from an admin PowerShell:
`mpm.exe install --release=R2026a --matlabroot="C:\Program Files\MATLAB\R2026a" --products Parallel_Computing_Toolbox`
(use MathWorks' `mpm.exe` from mathworks.com/mpm; the `mpm` on PATH is MiKTeX's).

*Original notes:*

Done on this PC: `ver` lists only **MATLAB, Simulink, Simscape, Simscape Electrical** (R2026a). `license('test', …)` returns 1 for Optimization, **Global Optimization**, Powertrain Blockset, Parallel Computing and Statistics. So they're licensed, just not installed.

To check yourself, in the MATLAB command window:
```matlab
ver                                   % installed toolboxes
license('test','GADS_Toolbox')        % 1 = licensed (Global Optimization)
exist('ga','file')                    % 2 = installed and on path, 0 = not installed
```
To install: **Home → Add-Ons → Get Add-Ons**, then search for and install:
- [ ] **Global Optimization Toolbox** (`ga`, `particleswarm`, `surrogateopt`, `patternsearch`)
- [ ] **Optimization Toolbox** (`fmincon`; Global Optimization depends on it)
- [ ] *Optional:* **Parallel Computing Toolbox** (`parsim`/`parfor`, which speeds up the grid sweep)
- [x] ~~*Optional:* Powertrain Blockset~~ (removed at your request; not needed for Track B)

If installing isn't possible, the fallback is `fminsearch` (base MATLAB, local, from multiple starts), compared against the sweep.

---

## D. To-do: modeling and analysis

### Model revision 2026-12-12 (after the requirement review, `REVIEW_requirements.md`) — current numbers
Three changes, then a full rebuild. **Numbers in steps 3–10 below that predate this note are superseded by this block** (step text kept for the history of decisions).
1. **Grade sustained by the genset alone** (`P.sweep.grade_genset_only = true`, default in `evaluate_design.m`): the 32 kW-genset design held 5° at 100 km/h for only ≈ 2.4 min. Nominal genset 40 → **60 kW** (grade needs 54.9 kW DC). Genset best point now 22.8 kW DC at 3095 rpm, still 230 g/kWh_dc.
2. **Inverter conduction with I²R**: P_cond = (6/π)·V_on·I_pk + 1.5·R_on·I_pk², V_on = 0.81 V, R_on = 2.97 mΩ from the Infineon FS400R07A1E3_S7 datasheet (V3.2, 2017-09-28; 125 °C; V_CE(sat) 1.60 V at 400 A, output-characteristic slope 1.97 mΩ, plus 1.00 mΩ lead resistance per switch). Replaces the course's flat 2 V drop (L29), which with an added R would double-count. Same V_on, R_on in the Simscape IGBT bridge: map 7–21 % below the circuit (L29 2·V_on·I_dc form 66–91 % low). Rated corner loss 2.86 kW (was 3.15). Efficiency now falls with torque (95.8–97.7 %).
3. **Battery cell layout**: 292 NiMH cells in series (350.4 V) × N_p strings (Lecture 32 Prius cell 1.2 V, 6.5 Ah, R and current limits per cell/string), `make_battery([], 'power', N_p)`; 2.28 kWh per string. Nominal **292s2p = 4.56 kWh**, 13.0 Ah, R_dis 0.087 Ω, 200 A / 180 A, ≈ 64 kW at 40 % SOC. Sweep and optimizer use integer N_p.
4. Inputs copied into `data/inputs/` (HW3 `veh.slx`, EPA Honda map file): the project needs nothing outside `final-project/`.

**Current results** (`run_all`, 2026-12-12):
- Step 3: motor 95.9 % at the rated corner; inverter 2.86 kW at rated (267 A dc), 97.6 % at 26 m/s cruise; generator 97.6 %; battery step 130 A → 11.3 V. Simscape: battery 23 mV, rectifier 1.6 %, PMSM 0.15 %, inverter 7–21 %.
- Steps 5–7 (nominal 85 kW / 60 kW / 292s2p / G 8), raw / SOC-corrected mpg: thermostatic UDDS 69.4 / 68.5 (2 starts, ΔSOC −0.4 %), HWFET 51.3 / 56.5 (3 starts, +5.0 %), **combined 62.5**; load-following UDDS 67.7 / 64.9 (17 starts), HWFET 52.6 / 55.0, combined 60.0. Thermostatic stays the baseline. Energy balance residual 1.3e-5 kWh.
- Step 8: 2430 designs (motor 70–130 kW ×9, genset 30–80 kW ×9, N_p 1–5, G 6–8.5 ×6); feasible thermostatic 530, load-following 632. Static failures: grade 1275, 0–60 962, 130 km/h 575. Best 85 / 55 / 5 strings (11.4 kWh) / 6.5 → **64.2** (th), 61.8 (lf). Controller sweep at nominal: thermostatic best 62.5 at P_on 21 kW, 55–65 %; load-following 59.7–60.4 (best K 50 kW, τ 10 s).
- Step 9 (1500 kg, N_p ≤ 4): ga **64.4** (84.8 kW / 59.3 kW / 4 strings / G 6.44, SOC 55.9–59.7 %, 1489 evaluations, 3.5 min); surrogateopt 64.2 (83.8 / 72.4 / 4 / 6.66, 1000, 3.3 min); load-following surrogateopt 61.9 (grid 61.8). Mass model (N_p ≤ 6): 46 Wh/kg → 81.3 / 54.7 / **2 strings** / 7.48, 1497 kg, 63.6; 75 Wh/kg → 82.9 / 54.9 / 2 / 7.02, 63.6.
- Step 10: **recommended 85 kW / 58 kW / 292s2p (4.56 kWh) / G 7.0, thermostatic SOC 50–56 %, genset at its 21.8 kW best point** → UDDS 68.5, HWFET 57.4, **combined 63.0 mpg** (65.3 raw), ΔSOC −1.4 / −1.2 %, 4 / 4 starts, 0–60 8.74 s, grade 54.7 of 58 kW, 130 km/h 30.2 kW, top speed 153 km/h; with the mass model 1499 kg, 63.0, feasible. Grid best and optimizer best fail 0–60 once mass is counted (1646 kg / 9.82 s, 1599 kg / 9.58 s). Highway penalty vs a best-case direct-drive engine: **+8.4 % fuel on HWFET**, −16.9 % on UDDS; generator + rectifier 96.9 %, inverter + motor 87.3 %, both conversions 84.6 % on HWFET (0.36 kWh, 6.2 % of the fuel energy).

### 0. Setup
- [x] Folders: `final-project/{models,scripts,data,results,paper}`.
- [ ] Put the project under git (cheap undo during the sweep work).
- [x] `init_params.m` → struct `P` (handout constants, grade, G = 8, r = 0.30, D2 targets, dt = 0.1 s) plus `cyc`. *Add component sizes and controller parameters as those steps are built.*
- [x] `data/udds.csv`, `data/hwfet.csv`; `scripts/load_cycle.m`.
- [x] `run_all.m`: rebuilds every figure and table from scratch (the "runs without editing" requirement). Steps 0–6 run cold in ≈ 4.5 min (2026-12-12). Add steps 7–10 to it as they are built.

### 1. Fix `veh.slx` → project wheel-demand model — **done 2026-11-28**
`models/veh_roadload.slx`, built by `scripts/build_veh_roadload.m` from a *copy* of `hw/hw3/veh.slx` (HW3 file unchanged, same hash). Run with `scripts/run_road_load.m`.
- [x] **Grade constant −2 → `P.alpha_deg` = 0.**
- [x] **Fixed step 1 s → `P.dt` = 0.1 s**; cycle from a From Workspace block (`cyc`, linear interpolation); stop time `P.t_end`.
- [x] No absolute path; the cycle is switchable per run (`Simulink.SimulationInput` in `run_road_load.m`).
- [x] Gains → `0.5*P.rho*P.Cd*P.A`, `P.m`, `P.Cr*P.m*P.g`, `P.m*P.g`, `P.mph2ms`.
- [x] Logs v, a, F_roll, F_aero, F_acc, F_grad, F_trac, P_wheel → `results/wheel_demand_{UDDS,HWFET}.mat`.
- [x] **Validated:** at Δt = 1 s, braking energy is UDDS 0.566 and HWFET 0.173 kWh (= TA); peaks are 33.8 / 27.6 kW. At Δt = 0.1 s: UDDS E+ 1.435 / E_brake 0.612 kWh, HWFET E+ 1.901 / E_brake 0.177 kWh. Distances are 11.99 km / 16.51 km (= 7.45 / 10.26 mi). Table in `results/road_load_summary.csv`; plots in `results/road_load_*.png`.
- [x] The model runs cold (InitFcn calls `init_params.m` if `P` is missing).
- [ ] Note for later: F_roll (147 N) is applied even at v = 0 (inherited from HW3). P_wheel is still 0 then, but zero F_trac when v = 0 before computing motor torque at standstill.
- [ ] Fix `P5.m` parameters (ρ = 1.2, Cd = 0.32, A = 2.3) if it's reused for the gradeability plot.

### 2. Size the traction motor (it carries the whole vehicle) — **done 2026-11-28**
`scripts/size_motor.m` → `results/motor_sizing_summary.csv`, `motor_envelope.png`, `motor_accel.png`; nominal values are in `init_params.m` (`P.mot`).
- [x] 0–60 ≤ 9 s: forward integration (ode45) with the adhesion limit; minimum P_pk = 76.8 kW at x = 4 → **P_pk = 80 kW** (0–60 = **8.66 s**). **T_pk = 322 N·m**, base speed 2375 rpm.
- [x] 100 km/h on 5° needs 51.7 kW at the shaft → **P_cont = 55 kW** (221 N·m). 130 km/h flat needs only 27.5 kW.
- [x] Max speed **9500 rpm** (≈ 134 km/h with G = 8, r = 0.30); constant-power speed ratio x = 4.
- [x] Envelope plot with every UDDS/HWFET point (0 outside the envelope) and the grade/top-speed points.
- Assumptions to state in the paper: η_fd = 0.95, δ = 1.05 (rotating-mass factor, also used in the road-load model's inertial force), μ = 0.9 with 60 % of the weight on the driven axle. The launch is adhesion-limited (wheel force = 1.09 × grip), so any x > 4 gives no further benefit.
- [x] **Decided: P_pk = 85 kW with δ = 1.05** (min 80.9 kW → 85 kW, 0–60 = **8.63 s**, T_pk = 342 N·m). With δ = 1 it would need 76.8 kW. Road load rerun with δ = 1.05: UDDS E_brake 0.651 kWh, HWFET 0.192 kWh at Δt = 0.1 s (reference check at Δt = 1 s, δ = 1 still matches 0.566 / 0.173). Cycles now need at most 100 N·m and 37 kW.
- **Paper point:** the cycles never use more than 96 N·m (about 30 % of T_pk) or 36 kW. The motor is sized by acceleration, not by the cycles, so the cycles run it in its low-torque, lower-efficiency region.
- [ ] Max motor speed sits only 4 km/h above the 130 km/h target. A lower G (sweep) gives more headroom.

### 3. Component models and stand-alone validation (handout step 2) — **built 2026-11-28**
`scripts/component_maps.m` → `results/comp_{motor_map,inverter,generator_map,battery}.png`, `results/component_summary.csv`. Functions: `make_machine`, `machine_power`, `inverter_dc`, `rectifier_dc`, `make_battery`, `battery_current`. Parameters in `init_params.m` (`P.mot`, `P.gen`, `P.inv`, `P.rect`, `P.bat`).
- [x] **Motor:** P6 loss law scaled by torque (T_pk/200 N·m) and speed (ω_max/1200 rad/s), losses by power, so relative efficiency matches the P6 map. **Windage changed:** set to 1 % of P_pk at ω_max (P6 scaling gives 12 %, which drops 26 m/s cruise efficiency from 88.6 % to 56.0 %). Peak 97.9 %, rated corner 95.9 %. Both quadrants, same loss law in regen. *Needs a citation for a typical PMSM windage share, or present it as an assumption.*
- [x] **Inverter:** ~~conduction 2·V_on·I_dc~~ (replaced, see validation below; V_on = 2 V, L29 P3) + switching 2 kW at 10 kHz at 89.3 kW / 400 V (L24 P3), scaled with I and V (v·i overlap). Loss = 11.7 V × |I_dc| → η ≈ 96.6 % at 342 V, independent of load. 3.1 kW at the rated corner. Course-sourced, so no datasheet needed.
- [x] **Generator:** same machine model, 40 kW placeholder, 6600 rpm (engine max), x = 2; 97.6 % at rated. Re-rate in step 4.
- [x] **Rectifier:** 2·V_F·I_dc, V_F = 0.8 V (HW7 diode); 99.5 % at 40 kW.
- [x] **Battery:** R_int model (separate charge/discharge R), Coulomb counting, OCV(SOC) from HW8, current limits, SOC window. Power cells by default (see below). Step check: ΔV = 143 A × 0.079 Ω = 11.3 V; `battery_current` reproduces the current exactly.
- [x] **Battery power fixed with power cells (2026-11-29):** `make_battery(E, 'power')` uses the Lecture 32 HEV pack (2004 Prius, slides 11–14: 6.5 Ah, R = 0.10 Ω discharge / 0.15 Ω charge, 100 A / 90 A max, SOC window 40–80 %), with R·Q scaled to 350 V and the HW8 OCV table kept. Conservative for Li-ion (book Table 11.2: Li-ion specific power > NiMH). **Nominal 5 kWh:** 14.3 Ah, R_dis = 0.079 Ω, R_ch = 0.118 Ω, 220 A / 198 A limits, ≈ 71 kW discharge at 40 % SOC → with the 40 kW genset it covers the ≈ 92 kW full-throttle DC demand. Pack power at 40 % SOC: 3 kWh 42 kW, 4 kWh 57 kW, 6 kWh 85 kW, 8 kWh 113 kW (sweep range). `make_battery(E, 'hw8')` keeps the HW8 cells for comparison. Simscape check (directional R_0, ±0.9·I_max pulses + 1C): max |ΔV| 23 mV, |ΔSOC| 0.04 %.
- [x] **Simscape validation (2026-11-28).** `scripts/build_benches.m` builds `models/bench_{battery,rectifier,inverter,pmsm}.slx`; `scripts/validate_components.m` runs them against the map functions → `results/val_*.png/.csv`, screenshots `results/model_bench_*.png`.
  - **Battery** (Battery (Table-Based), ±100 A pulses + 1C to 17 % SOC): max |ΔV| = 3.6 mV, max |ΔSOC| = 0.006 %. `battery_current` returns the circuit current exactly.
  - **Rectifier** (EMF + R-L + diode bridge, 5–36 kW): loss within 1.0–1.6 % of 2·V_F·I_dc.
  - **PMSM** (voltage-fed, i_d = 0, p = 4, ψ = 0.199 Wb, R_s = 0.023 Ω chosen so 1.5·R_s·i_q² = k_c·T²; speed losses as friction): terminal power within 0.15 % at 7 points, both quadrants. Limitation: above base speed the bench needs more voltage than V_dc/√3 (no field weakening, so no i_d copper loss); state it.
  - **Inverter** (IGBT bridge, V_on = 2 V, 10 kHz PWM, R-L load): **the L29 model 2·V_on·I_dc underestimates conduction loss by 35 % (full load) to 89 % (light load)**, because each leg carries the phase current, not I_dc. (6/π)·V_on·I_pk matches within 7–12 %. Switching loss is not in the circuit (ideal switching), so it is not validated.
- [x] **Inverter model replaced (2026-11-28):** conduction is now (6/π)·V_on·I_pk with I_pk = |T|/k_t (`inverter_dc(P_ac, V_dc, INV, I_pk)`). k_t = 1.5·p·ψ = 1.19 N·m/A (p = 4, ψ = 0.199 Wb in `make_machine`, the same constants used in the PMSM circuit). Switching term unchanged. Simscape check: conduction within 7–12 % (L29 form was 35–89 % low). Inverter efficiency now depends on speed: ≈ 95 % at 1000 rpm, 96.6 % at base speed, 97.4 % at 26 m/s cruise. Paper point: the course's two-device I_dc approximation underestimates conduction loss; show `results/val_inverter.png`.
- [ ] Per-cycle DC energy (motor + inverter, no limits): UDDS 1.83 kWh drawn / 0.52 kWh regen (109 Wh/km net); HWFET 2.36 / 0.15 kWh (134 Wh/km net).

*Original plan:*
- [ ] **Motor:** scale the P6 loss law (k_c, k_i, k_w, P₀) to the rated power; add T_max(ω) = min(T_pk, P_pk/ω); **generating quadrant**: P_elec = T·ω + P_loss for T < 0, with the regen torque limit. → *efficiency map plot, both quadrants, rated point marked.*
- [ ] **Inverter:** P_cond = V_CE0·I + r_CE·I² (L29 Problem 3), P_sw = f_sw·(E_on + E_off)·(I/I_ref)·(V_dc/V_ref) (L24). Use IGBT datasheet values (cite). → *loss vs. current plot, loss at rated current.*
- [ ] **Generator:** PMSM loss model in generating mode, sized to the genset. → *efficiency map plus rated-point value.*
- [ ] **Rectifier:** three-phase diode bridge (L13), P_loss ≈ 2·V_F·I_dc.
- [ ] **Battery:** OCV(SOC) from `hw8_params.m`, R_int, Coulomb counting (L34 form), I from P = V_oc·I − R·I², SOC window, charge and discharge power limits; N_s × N_p optional (TA). → *OCV vs. SOC plot; voltage sag for a current step (ΔV = I·R).*
- [ ] **Required:** build Simscape Electrical benches (`PMSM` + `Converter (Three-Phase)`, `Battery (Table-Based)`, `Rectifier (Three-Phase)`) and show they match the map models at the test points. Take screenshots.

### 4. Genset model and best point (handout step 3) — **done 2026-12-12**
`scripts/import_honda_map.m` → `data/honda_L15B7.mat` (EPA ALPHA map parsed from `hw/hw5/7- engine_…m`; 130 kW, min BSFC 223 g/kWh at 3000 rpm). `scripts/make_genset.m` (called in `init_params.m` as `P.gs = make_genset(40e3, P)`), `scripts/genset_analysis.m` → `results/genset_map.png`, `genset_ool.png`, `genset_summary.csv`, `genset_ool.mat`. Fuel constants `P.fuel` (33.7 kWh/gal, 2.82 kg/gal → 43.0 kJ/g).
- [x] Engine + generator + rectifier → one unit: fuel (g/s) in, P_DC out. Generator sized to the scaled engine (41.1 kW, 6600 rpm, x = 2, direct drive).
- [x] **Size scaling:** engine torque and fuel scaled by k (BSFC unchanged at the same speed and relative load = displacement scaling); k = 0.316 for 40 kW DC (41.1 kW engine, ≈ 0.47 L equivalent). State the assumption (no change in friction/heat-loss share with size).
- [x] **Optimal operating line** on a 140 × 150 speed–torque grid. **Best point: 15.0 kW DC at 3095 rpm, 48 N·m, 0.96 g/s → 230 g/kWh_dc, 36.3 % fuel→DC.** Flat (≤ 235 g/kWh_dc) from ≈ 9 to 21 kW.
- [x] **Rating:** holding 130 km/h needs 30.6 kW DC (motor + inverter); 40 kW gives 31 % margin. 100 km/h needs 16.4 kW, 90 km/h 13.0 kW.
- **Paper/sweep point:** above ≈ 22 kW the scaled turbo engine enters its enrichment region (BSFC 300–370 g/kWh); at 130 km/h the 40 kW genset runs at only 24 % efficiency. A larger genset puts highway power nearer the sweet spot but costs at low load → genset rating is a key sweep variable.

### 5. Thermostatic controller (handout step 4) — **done 2026-12-12**
`scripts/simulate_series.m` (backward-facing cycle simulation used by every controller, the sweep and the optimizer: wheel force → motor → inverter → DC bus; battery = bus demand − genset; regen limited by the motor envelope and the battery charge limit, rest to friction brakes; genset fuel from the optimal operating line; energy-flow totals in `R.E`). `scripts/run_thermostatic.m` → `results/thermo_{UDDS,HWFET}.png/.mat`, `thermo_summary.csv`. Parameters `P.ctl.th` in `init_params.m`.
- [x] Genset on at its best point (15.0 kW DC, 3095 rpm) when SOC ≤ 55 %, off at SOC ≥ 65 %; SOC0 = 60 %.
- [x] **Charge sustaining:** SOC stays in 54.7–65.5 %; end ΔSOC = +2.9 % (UDDS), −0.4 % (HWFET). Fuel also reported with the ΔSOC correction: chemical-energy change ÷ (LHV × best genset efficiency 36.3 %). *State this method.*
- [x] **UDDS: 342 g fuel, 61.4 mpg (67.9 mpg corrected), 2 starts, 357 s on, 7.9 Ah throughput. HWFET: 505 g, 57.3 mpg (56.8 corrected), 2 starts, 526 s on, 5.0 Ah.** Battery current 119 A max / −136 A min (limits 220 / −198 A); no unmet demand; DC-bus energy balance closes to 1e-14 kWh.
- [x] All braking is recovered (UDDS 0.52 kWh DC back to the bus); cycle braking never reaches the motor or charge limits, so friction braking is 0. No low-speed regen cut-off is modeled — state it.
- [ ] Not modeled yet: minimum engine on/off time and a start fuel penalty (consideration E5). Only 2 starts per cycle here, so the effect is small; needs a cited value if added.

### 6. Load-following controller and comparison (handout step 5) — **done 2026-12-12**
Load-following branch in `scripts/simulate_series.m`; parameters `P.ctl.lf` in `init_params.m`. `scripts/run_controllers.m` → `results/ctl_summary.csv`, `ctl_{UDDS,HWFET}.png` (genset power + SOC, both controllers), `ctl_operating_points.png` (engine points on the BSFC map, 4 sets), `ctl_{th,lf}_{UDDS,HWFET}.mat`.
- [x] Load-following: P_cmd = first-order average of the DC bus demand (τ = 30 s) + 150 kW × (0.60 − SOC), on the OOL, clipped to [5, 40] kW, rate-limited 2 kW/s; starts at P_cmd ≥ 6 kW or SOC ≤ 45 %, stops at P_cmd < 4 kW (and SOC ≥ 50 %). Parameters are hand-picked first values — the sweep/optimizer can tune τ, K_soc and the thresholds.
- [x] **Comparison (SOC-corrected mpg):**

| Cycle | Controller | mpg (raw / corrected) | ΔSOC | starts | engine on | battery Ah | mean genset kW | g/kWh_dc |
|---|---|---|---|---|---|---|---|---|
| UDDS | Thermostatic | 61.4 / **67.9** | +2.9 % | 2 | 357 s | 7.9 | 15.0 | 230 |
| UDDS | Load-following | 69.4 / **66.1** | −1.3 % | **17** | 568 s | 6.0 | 8.0 | 239 |
| HWFET | Thermostatic | 57.3 / **56.8** | −0.4 % | 2 | 526 s | 5.0 | 15.0 | 230 |
| HWFET | Load-following | 53.9 / **56.4** | +2.1 % | 2 | 717 s | 3.0 | 11.6 | 233 |

- **Paper points:** thermostatic is slightly better on fuel (always at the 230 g/kWh best point) but cycles the battery harder (+30–70 % Ah throughput, wider SOC swing 55–65 % vs 57–62 %). Load-following runs at lower power along the OOL (8–12 kW, 233–239 g/kWh) and on UDDS starts the engine 17 times — start penalty / minimum on-time (E5) would penalize it further. The margin between controllers (≈ 1–3 %) is smaller than the ΔSOC correction itself, so state the correction method clearly.
- [ ] Optional: minimum on-time and start fuel penalty (needs a cited value); tune load-following parameters in step 8/9.

### 7. Baseline (handout step 6) — **done 2026-12-12**
`scripts/run_baseline.m` (nominal `init_params.m`, both controllers, calls `simulate_series`) → `results/baseline_summary.csv`, `baseline_energy_flow.png` (waterfall, 2 cycles × 2 controllers), `baseline_soc.png`, `baseline_mpg.png`. Runs cold from any folder in ≈ 35 s; added to `run_all.m`.
- [x] Nominal set: UDDS, HWFET and combined (55/45 harmonic) MPG:

| Controller | UDDS raw / corr. | HWFET raw / corr. | **Combined raw / corr.** |
|---|---|---|---|
| Thermostatic | 61.4 / 67.9 | 57.3 / 56.8 | 59.5 / **62.4** |
| Load-following | 69.4 / 66.1 | 53.9 / 56.4 | 61.4 / **61.3** |

- **Baseline = thermostatic** (best SOC-corrected combined, 62.4 vs 61.3 mpg; 2 starts per cycle vs 17 on UDDS). Raw combined favours load-following only because it ends UDDS with −1.3 % SOC; the corrected numbers are the fair comparison.
- [x] **Energy flow** (kWh, thermostatic UDDS / HWFET): fuel 4.087 / 6.030 → genset loss 2.601 / 3.838 → genset DC 1.485 / 2.192 → battery loss 0.032 / 0.021, ΔSOC stored +0.142 / −0.019 (drawn) → braking energy at wheels 0.651 / 0.192, all recovered (friction braking 0) → inverter loss 0.084 / 0.069, motor loss 0.294 / 0.287, final-drive loss 0.110 / 0.110 → wheel traction 1.476 / 1.916. Inverter, motor and final-drive losses include the regen path. Waterfall, no Sankey.
- [x] **Balance closes:** fuel + wheel braking − Σ sinks = −1.0e-5 kWh (UDDS th), −6.9e-6 (HWFET th), ≤ 0.0003 % of fuel for all four runs. The remainder is the mean-OCV approximation in `R.E.bat_dchem`; with the exact ∫V_oc(SOC)·I dt the residual is ≈ 1e-15 kWh. DC-bus balance (genset + battery = inverter DC) ≈ 1e-14 kWh.
- **Paper points:** the genset loses 64 % of the fuel energy (36.3 % fuel→DC at the best point) and dominates; the electric path from DC bus to wheels (battery + inverter + motor + final drive) loses ≈ 0.5 kWh per cycle. Regen returns 0.65 kWh at the wheels on UDDS (≈ 44 % of the traction energy) but only 0.19 kWh on HWFET (10 %).
- [x] SOC trajectory: thermostatic 54.7–65.5 % (UDDS), 54.8–65.0 % (HWFET); load-following stays within 57.5–62.1 %.

### 8. Grid sweep (handout step 7) — **done 2026-12-12**
`scripts/evaluate_design.m` (checks + both cycles for one design), `scripts/run_sweep.m` (grid, parallel pool, ≈ 13 min on 8 workers), `scripts/plot_sweep.m` (figures from `results/sweep_results.mat`) → `results/sweep_grid.csv` (every design), `sweep_summary.csv`, `sweep_controller.csv`, `sweep_1d.png`, `sweep_maps.png`, `sweep_controller.png`. Added to `run_all.m`.
- [x] Grid: motor P_pk 70–130 kW (9), genset 20–60 kW (9), battery 2–10 kWh (7), G 6–8.5 (6) = **3402 designs × 2 controllers × 2 cycles**. Held fixed: **mass 1500 kg (E8)**, motor 9500 rpm and x = 4, P_cont/P_pk = 55/85, power cells, controllers as in `init_params.m` (thermostatic P_on = the genset's best point; load-following P_max = rating).
- [x] Feasibility per point:
  - 0–60 ≤ 9 s with the motor envelope, adhesion **and the DC power limit** (genset rating + battery discharge limit at 40 % SOC). Reproduces 8.63 s at the nominal design.
  - 130 km/h: motor max speed and continuous envelope, DC power ≤ genset rating (genset alone).
  - 5° at 100 km/h: motor continuous envelope, DC power ≤ genset + battery (`P.sweep.grade_genset_only = true` makes it genset-only; nominal needs 55 kW DC, so that would push the genset to ≥ 55 kW).
  - Cycles: demand always met (motor and battery current limits), SOC within 40–80 %, **charge sustaining |ΔSOC| ≤ 5 %** per cycle (the handout asks for the pack to end "at essentially the SOC it started at"; 5 % is the nominal thermostatic band half-width; the remainder is handled by the SOC correction).
- [x] **Results:** feasible designs: thermostatic 674, load-following 984 of 3402. Static failures: 0–60 1731, 130 km/h 1456, grade 840. With a ±5 % band and a 5 % tolerance, thermostatic designs near the limit pass or fail depending on where in the band the cycle ends (scattered grey cells in `sweep_maps.png`); the optimizer narrows the band.

| Controller | Design | Motor / genset / battery / G | 0–60 | UDDS / HWFET / **combined** (corrected) |
|---|---|---|---|---|
| Thermostatic | nominal | 85 kW / 40 kW / 5 kWh / 8 | 8.63 s | 67.9 / 56.8 / **62.4** |
| Thermostatic | best feasible | 85 / 35 / 10 / 6.5 | 8.92 s | 69.1 / 58.2 / **63.7** (+2.1 %) |
| Load-following | nominal | 85 / 40 / 5 / 8 | 8.63 s | 66.1 / 56.4 / **61.3** |
| Load-following | best feasible | 85 / 35 / 10 / 6.5 | 8.92 s | 67.8 / 57.7 / **62.8** |

  Best with ≤ 5 kWh: 85 / 35 / 5 / 6.5 → 63.3 (th), 62.4 (lf).
- **Trends (paper points):**
  - **Motor:** MPG falls ≈ 0.11 mpg per kW of peak power; the smallest motor that meets 0–60 and the grade wins (85 kW at G = 6.5–8, 90 kW at G = 6). The cycles use ≤ 30 % of the motor, so a bigger motor only adds no-load losses.
  - **G:** lower is better (lower motor speed → less iron and windage loss), until 0–60 fails at G = 6 for 85 kW; G = 8.5 fails 130 km/h (top speed 126 km/h).
  - **Genset:** below 32.5 kW the 130 km/h target fails. Thermostatic is almost flat (always at the 230 g/kWh best point); load-following peaks at 35 kW and drops for larger gensets (its OOL power level at cycle loads sits further below the sweet spot).
  - **Battery:** ≤ 3 kWh fails 0–60 (DC power limit) or the cycle current limits; MPG rises slowly with size (lower R → lower loss, more regen accepted). **The best point is at the grid edge (10 kWh) only because mass is held at 1500 kg** — with mass growing with battery size the optimum would move down (decision E8).
- [x] **Controller parameters at the nominal hardware** (`sweep_controller.png`): thermostatic is best at P_on = 15 kW (the genset's best point), 62.4–62.5 mpg for any band; P_on ≥ 24 kW drops to 37–56 mpg (enrichment region); P_on ≤ 10 kW fails charge sustaining for wide bands. Load-following is insensitive: 60.9–61.5 mpg over K_soc 50–400 kW and τ 10–120 s (best 61.5 at K_soc = 50 kW, τ = 10 s).
- [x] E8 decided (2026-12-12): main results keep **m = 1500 kg** (the IEEE guidelines say both tracks use the handout's 1500 kg); mass growing with component size is a sensitivity study in step 9.

### 9. Global optimization (handout step "1", really 8) — **done 2026-12-12**
`scripts/opt_objective.m` (design vector → objective + constraint margins, via `evaluate_design`), `scripts/opt_penalized.m` (ga fitness), `scripts/run_optimization.m` (5 runs, 6–13 min on 8 workers depending on machine load) → `results/opt_summary.csv`, `opt_results.mat`, `opt_convergence.png`. Added to `run_all.m`.
- [x] Variables (handout design variables): motor P_pk 70–130 kW, genset 20–60 kW, battery 2–10 kWh, G 6–8.5, plus the genset control parameters: thermostatic engine-on SOC 0.42–0.60 and band width 0.02–0.20 (engine-off = on + band, start SOC = middle of the band), load-following K_soc 50–400 kW and τ 10–120 s.
- [x] Objective: combined fuel use [gal/100 mi] = 100·(0.55/MPG_UDDS + 0.45/MPG_HWFET), SOC-corrected. Constraints as in step 8 (0–60 incl. the DC power limit, 130 km/h on the genset alone, grade, demand met, SOC window, |ΔSOC| ≤ 5 %), as continuous margins (`surrogateopt` nonlinear inequalities with ConstraintTolerance 1e-6; `ga` with a penalty of 10 gal/100 mi per unit violation).
- [x] **Results (mass 1500 kg):**

| Run | Evaluations | Wall time | Motor / genset / battery / G | Control | 0–60 | UDDS / HWFET / **combined** |
|---|---|---|---|---|---|---|
| Grid sweep best, thermostatic | 3402 designs (× 2 controllers) | 6.5–12.8 min (both) | 85 / 35 / 10 / 6.5 | SOC 55–65 % | 8.92 s | 69.1 / 58.2 / **63.7** |
| surrogateopt, thermostatic | 1000 | 1.0–2.4 min | 83.5 / 31.1 / 9.05 / 6.74 | SOC 42.7–56.4 % | 9.00 s | 69.2 / 58.1 / **63.7** |
| ga, thermostatic | 1488 | 1.2–3.3 min | 85.7 / 30.1 / 10.0 / 6.17 | SOC 59.6–65.6 % | 8.99 s | 69.2 / 58.3 / **63.9** |
| Grid sweep best, load-following | 3402 | (above) | 85 / 35 / 10 / 6.5 | K 150 kW, τ 30 s | 8.92 s | 67.8 / 57.7 / **62.8** |
| surrogateopt, load-following | 1000 | 1.0–2.4 min | 84.5 / 31.6 / 8.9 / 6.76 | K 69 kW, τ 85 s | 8.88 s | 67.9 / 57.7 / **62.9** |

  Numbers are from the final run (`results/opt_summary.csv`); wall-time ranges span a quiet machine and a full `run_all`. A buildable design with margins is chosen in step 10.

- **Paper points:**
  - ga beats the grid by 0.13 mpg (0.2 %); surrogateopt matches it (63.7) or beats it by 0.1 depending on the run, with 2.3–3.4× fewer designs evaluated and ≈ 2–3× less wall time per controller (the grid's time covers both controllers). The objective is very flat near the optimum: every feasible design on the active constraints lands at 63.7–63.9 mpg.
  - The optimum sits on the active constraints: **0–60 = 9.00 s** (motor as small and G as low as the acceleration target allows), genset just above the 130 km/h requirement (≈ 30.6 kW DC), battery at its upper bound when mass is fixed.
  - The thermostatic controller stays ahead of load-following after both are tuned (63.7–63.9 vs 62.9–63.2).
  - surrogateopt is not exactly repeatable with a parallel pool (thermostatic 63.73–63.83 and load-following 62.93–63.25 mpg across four runs); ga is seeded (rng) and repeated exactly.
- [x] **Mass sensitivity (thermostatic, battery bound raised to 15 kWh, mass = 1500 kg + slopes × (size − nominal), `P.massmodel`):**
  - 46 Wh/kg (Lecture 32 NiMH, same pack as the battery model): 84.0 kW / 30.0 kW / **4.5 kWh** / G 6.33, 1483 kg → **63.9 mpg** (earlier runs: 3.8–4.8 kWh, 63.9–64.0 mpg).
  - 75 Wh/kg (Argonne Table 12 PHEV packs): 85.0 / 32.6 / **4.2 kWh** / G 6.19, 1485 kg → 63.7 mpg (earlier runs: 4.2–5.5 kWh, 63.5–63.7; below the 46 Wh/kg result although a lighter pack cannot be worse, so these are local optima on a flat, noisy landscape).
  - With mass counted, **the battery optimum moves from the 10 kWh bound to ≈ 4–5 kWh**; motor and genset barely change (their mass slopes are small: 0.064 and 0.495 kg/kW). Fuel economy changes < 0.5 %.
- [ ] Optional: tighten the charge-sustaining handling (e.g. an initial SOC chosen so each cycle ends where it started) if the 5 % tolerance is questioned.

### 10. Recommendation (handout step "2", really 9) — **done 2026-12-12**
`scripts/run_recommendation.m` (≈ 1 min) → `results/rec_spec.csv` (specification), `rec_compare.csv`, `rec_losses.png`, `rec_cycles.png`, `highway_penalty.png/.csv`, `rec_results.mat`. Added to `run_all.m`; figures in `figures/10_recommendation/`.
- [x] **Recommended design: 85 kW / 55 kW PMSM (342 N·m, 9500 rpm), G = 7.0, 32 kW genset (Honda L15B7 map scaled by k = 0.253, 32.9 kW engine, best point 12.0 kW DC at 3095 rpm, 230 g/kWh_dc), 5 kWh power-cell battery (14.3 Ah, 71 kW at 40 % SOC), thermostatic control: genset on at 50 % SOC, off at 58 %, at its best point.**
  - Performance: 0–60 **8.74 s** (3 % margin), 130 km/h needs 30.2 kW DC vs 32 kW (6 % margin), grade needs 54.9 of 102.7 kW available, top speed 153 km/h.
  - Fuel economy (1500 kg): UDDS **68.5**, HWFET **57.7**, combined **63.2 mpg** SOC-corrected (61.1 raw); ΔSOC −0.1 / +3.1 %; 2 / 1 engine starts. With mass growing with size: 1495 kg, 63.2 mpg, still feasible.
- [x] **Why not the optimizer's answer:** the optimum (85.7 kW / 30.1 kW / 10 kWh / G 6.17, 63.9 mpg) sits exactly on 0–60 = 9.0 s and on the battery bound. With mass counted it weighs ≈ 1603 kg and **fails 0–60 (9.6 s)**; same for the grid best (1606 kg, 9.58 s). The recommended design gives up 0.7 mpg (1.1 %) at fixed mass for margin on every constraint and feasibility under both mass assumptions (`rec_compare.csv`). It is +1.2 % over the nominal baseline (62.4 mpg).
- [x] **Physical explanation (paper points, `rec_losses.png`):**
  - The engine loss is ≈ 62 % of the fuel energy and fixed per kWh of DC energy, because the thermostatic genset always runs at its 230 g/kWh best point (37.5 % fuel→shaft, 96.9 % generator + rectifier). Scaling the engine keeps BSFC unchanged, so **the genset rating does not change its efficiency; it is set by the 130 km/h requirement** (smallest rating that holds it, plus margin).
  - Fuel economy is therefore decided by the electrical path. **Motor:** sized by 0–60 and the grade, but the cycles use < 30 % of it, so a bigger motor only adds speed-dependent (iron, windage) and constant losses → smallest feasible motor. **G:** lower G lowers motor speed and those losses (HWFET motor loss 0.287 → 0.259 kWh going from G = 8 to 7), until 0–60 runs out of wheel torque → G as low as the acceleration target allows. **Battery:** a larger pack has lower resistance loss and accepts more regen, but the gain is small (≈ 0.1 mpg per kWh) and disappears once its mass is counted.
- [x] **Highway double-conversion penalty (`highway_penalty.png/.csv`):** energy-weighted efficiencies on HWFET: generator + rectifier 96.9 %, inverter + motor 87.0 % → **both conversions 84.3 %**; the conversion loss is 0.38 kWh = 5.9 % of the fuel energy. Against the same engine driving the wheels directly through the final drive and an ideal lossless variable ratio on its own best-efficiency line (fuel cut at zero demand, no regen — the best case for direct drive), the series HEV uses **6.4 % more fuel on HWFET** (57.7 vs 61.4 mpg) but **19 % less on UDDS** (68.5 vs 55.4 mpg; the direct-drive engine is also 2.8 s short of power on UDDS). So yes, the penalty shows on the highway, it is single-digit, and the city gain outweighs it in the 55/45 combined number.

## E. Other considerations I spotted

1. **The P6 loss coefficients are a homework toy, and G = 8 puts the highway in their worst corner.** At HWFET cruise (≈ 26 m/s → ω ≈ 690 rad/s) the windage term k_w·ω³ ≈ 3.3 kW, which is why your P6 got only 73.7 % at cruise. That makes the series HEV look much worse on the highway than a real PMSM would. Either rescale k_w (and k_i) to a realistic PMSM map (cite the source), or keep P6 and *discuss* it. Expect the G sweep to push G down.
2. **(Resolved in step 4: engine scaled by k.)** **The genset is too small for the Honda engine's sweet spot.** The L15B7 is ~96 kW; a ~30–40 kW genset operates it at low load, where BSFC is poor, unless you scale the map (step 4). Say which one you do.
3. **No generator data exists in the course files.** You need a source: reuse the motor loss law in generating mode, or a published PMSM generator map. Same for the IGBT datasheet values.
4. **DC bus voltage:** simplest is the battery directly on the bus (~350 V, HW8), with no DC-DC. The HW6/HW7 boost to 650 V is optional; state the choice.
5. **Engine start/stop realism:** minimum on/off time and a start fuel penalty, or the thermostatic controller chatters and the start counts look unrealistically good or bad.
6. **Regen limits:** the regen torque is limited by the motor's generating envelope *and* the battery's charge-power limit. The rest goes to the friction brakes. Report regen energy recovered vs. the 0.566 / 0.173 kWh available.
7. **Fuel-to-MPG conversion:** gasoline ≈ 0.745 kg/L (≈ 2.82 kg/gal), 33.7 kWh/gal. Combined = 1/(0.55/MPG_city + 0.45/MPG_hwy). Cite the constants.
8. **Mass vs. component size** in the sweep (kg/kW, kg/kWh): optional, but say it's held at 1500 kg if you skip it.
9. **Accessory load** (e.g., 300–500 W constant): optional; state the assumption.
10. **MATLAB version:** models are saved in R2026a. If the grader's MATLAB is older, they won't open. Also save a copy with *Export Model to Previous Version* (ask the TA which release).
11. **Run time:** the sweep plus optimizer may need thousands of simulations. Keep the cycle model fast (vectorized MATLAB or Simulink with a fixed step and no Simscape in the loop); Parallel Computing helps.
12. **Literature (≥ 5 references, ≥ 3 peer-reviewed). Find these early.** Candidates to verify before citing: Jalil, Kheir & Salman, rule-based EMS for a series HEV (ACC 1997; thermostatic vs. power-follower); Gao, Mi & Emadi, "Modeling and simulation of electric and hybrid vehicles," *Proc. IEEE* 2007; Wipke, Cuddy & Burch, ADVISOR 2.1, *IEEE Trans. Veh. Technol.* 1999; plus the book (Ch. 3, 14, 15), the EPA ALPHA Honda map (citation in `hw/hw5/1- Package Content…docx`), and the IGBT datasheet.
13. **Paper format:** use the IEEE template (IEEEtran, e.g., Overleaf). The course's `latex-article-pdf` style is for homework, not this paper.

## F. To-do: paper (rubric weight in brackets) — **written 2026-12-14** (`paper/paper.pdf`, 10 pages; `paper/paper.docx`); author name and email are placeholders

- [x] Title, author, Purdue affiliation, 150–200-word abstract with key numbers, 4–5 index terms.
- [x] I. Introduction **[10 %]**: motivation, literature, why series, contributions, outline.
- [x] II. System description **[10 %]**: original architecture diagram (engine → gen → rectifier → DC bus ← battery; DC bus → inverter → motor → FD → wheels), modes, parameter table with units and sources.
- [x] III. Mathematical modeling **[20 %]**: numbered equations for road load, motor, inverter, genset/BSFC, rectifier, battery, both controllers; every symbol defined; assumptions and limitations.
- [x] IV. Simulation methodology **[15 %]**: environment, solver and step, initialization, cycles, controller parameters, validation tests, sweep grid, optimizer settings.
- [x] V. Results and discussion **[30 %]**: all required plots and tables; interpretation; plausibility checks (energy balance closes, section A numbers).
- [x] VI. Conclusion **[10 %]**: quantitative, trade-offs, limitations, future work, no new results.
- [x] Formatting, figures and references **[5 %]**: captions, labeled axes with units, IEEE numbered citations.

## G. Submission checklist

- [x] IEEE paper (PDF, 6–8 pages)
- [x] Models plus `init_params.m` plus `run_all.m`, which run without editing
- [x] Scripts and data reproducing every figure, table and optimization result
- [x] Model screenshots and architecture diagram
- [x] Component validation: motor efficiency map, inverter loss curve, generator efficiency, battery OCV vs. SOC
- [x] Genset fuel vs. DC power, best point marked
- [x] 2 controllers × 2 cycles: SOC, engine on/off, operating points on the BSFC map
- [x] Baseline energy flow
- [x] Design-space plots with the feasible region marked
- [x] Final powertrain specification and control strategy
