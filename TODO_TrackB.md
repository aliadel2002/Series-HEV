# ECE 51018 Final Project — Track B (Series HEV), Solo — To-Do

Sources: `lec31/HEV_Final_Project_Handout.pdf` (governs the technical requirements), `lec31/ECE_51018_Final_Project_IEEE_Guidelinesb.docx` (paper and rubric), `lec31/ProjectIntroduction_transcript.txt` (TA walkthrough), `hw/hw3/veh.slx` plus your HW3 grading feedback.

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
- **Due date:** not in the L31–L37 transcripts or the handout. **Check Brightspace.**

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

### 0. Setup
- [x] Folders: `final-project/{models,scripts,data,results,paper}`.
- [ ] Put the project under git (cheap undo during the sweep work).
- [x] `init_params.m` → struct `P` (handout constants, grade, G = 8, r = 0.30, D2 targets, dt = 0.1 s) plus `cyc`. *Add component sizes and controller parameters as those steps are built.*
- [x] `data/udds.csv`, `data/hwfet.csv`; `scripts/load_cycle.m`.
- [ ] `run_all.m`: rebuilds every figure and table from scratch (the "runs without editing" requirement).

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

### 4. Genset model and best point (handout step 3)
- [ ] Honda L15B7 map (`hw/hw5/6- …Fuel Map Data.xlsx`, `7- engine_…m`) + generator + rectifier → one unit: fuel in, P_DC out.
- [ ] For each P_DC: min-fuel (ω, T) → **optimal operating line**.
- [ ] → *fuel rate (g/s) and BSFC (g/kWh) vs. P_DC with the best-efficiency point marked.*
- [ ] Genset size scaling: scale the engine torque axis by P_rated/P_Honda (BSFC unchanged). State the assumption.

### 5. Thermostatic controller (handout step 4)
- [ ] Genset on at its best point when SOC ≤ SOC_on, off at SOC ≥ SOC_off (hysteresis); battery covers the rest.
- [ ] Charge sustaining on **UDDS**: |SOC_end − SOC_0| within tolerance (tune SOC_0 or apply an equivalent-fuel ΔSOC correction; state which).

### 6. Load-following controller and comparison (handout step 5)
- [ ] P_gen = moving-average(P_demand) + K·(SOC_target − SOC), held on the optimal line, clipped to [P_min, P_max], **rate-limited**.
- [ ] For 2 controllers × 2 cycles, report: fuel, MPG, number of engine starts and stops, battery throughput (∫|P_b|dt, Ah), engine operating points. → *SOC(t), engine on/off(t), points on the BSFC map (4 sets).*

### 7. Baseline (handout step 6)
- [ ] Nominal set: UDDS, HWFET and combined (55/45 harmonic) MPG.
- [ ] **Energy flow:** fuel → engine loss → generator and rectifier loss → battery loss/ΔSOC → inverter loss → motor loss → wheel (aero, rolling, friction brake) plus regen recovered. Sankey or stacked bar.
- [ ] SOC trajectory.

### 8. Grid sweep (handout step 7)
- [ ] Variables: motor power, genset power, battery size (N_s × N_p or kWh), G, controller parameters.
- [ ] Feasibility per point: 0–60 ≤ 9 s, 130 km/h sustained by the genset alone, 5° at 100 km/h, battery power and C-rate never exceeded, SOC in its window, charge sustaining.
- [ ] → *MPG vs. motor power, genset power and battery size, **infeasible region shaded.***

### 9. Global optimization (handout step "1", really 8)
- [ ] Objective: min combined fuel subject to the constraints (penalty or nonlinear constraints). Use `ga` or `surrogateopt` (needs section C).
- [ ] Compare with the best sweep point: answer, number of simulations, wall time.

### 10. Recommendation (handout step "2", really 9)
- [ ] Final spec table: motor, inverter, genset, battery, G, strategy and parameters.
- [ ] Physical explanation of where the optimum sits.
- [ ] Optional: highway double-conversion penalty, η_gen·η_rect·η_inv·η_mot on HWFET vs. direct engine drive.

## E. Other considerations I spotted

1. **The P6 loss coefficients are a homework toy, and G = 8 puts the highway in their worst corner.** At HWFET cruise (≈ 26 m/s → ω ≈ 690 rad/s) the windage term k_w·ω³ ≈ 3.3 kW, which is why your P6 got only 73.7 % at cruise. That makes the series HEV look much worse on the highway than a real PMSM would. Either rescale k_w (and k_i) to a realistic PMSM map (cite the source), or keep P6 and *discuss* it. Expect the G sweep to push G down.
2. **The genset is too small for the Honda engine's sweet spot.** The L15B7 is ~96 kW; a ~30–40 kW genset operates it at low load, where BSFC is poor, unless you scale the map (step 4). Say which one you do.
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

## F. To-do: paper (rubric weight in brackets)

- [ ] Title, author, Purdue affiliation, 150–200-word abstract with key numbers, 4–5 index terms.
- [ ] I. Introduction **[10 %]**: motivation, literature, why series, contributions, outline.
- [ ] II. System description **[10 %]**: original architecture diagram (engine → gen → rectifier → DC bus ← battery; DC bus → inverter → motor → FD → wheels), modes, parameter table with units and sources.
- [ ] III. Mathematical modeling **[20 %]**: numbered equations for road load, motor, inverter, genset/BSFC, rectifier, battery, both controllers; every symbol defined; assumptions and limitations.
- [ ] IV. Simulation methodology **[15 %]**: environment, solver and step, initialization, cycles, controller parameters, validation tests, sweep grid, optimizer settings.
- [ ] V. Results and discussion **[30 %]**: all required plots and tables; interpretation; plausibility checks (energy balance closes, section A numbers).
- [ ] VI. Conclusion **[10 %]**: quantitative, trade-offs, limitations, future work, no new results.
- [ ] Formatting, figures and references **[5 %]**: captions, labeled axes with units, IEEE numbered citations.

## G. Submission checklist

- [ ] IEEE paper (PDF, 6–8 pages)
- [ ] Models plus `init_params.m` plus `run_all.m`, which run without editing
- [ ] Scripts and data reproducing every figure, table and optimization result
- [ ] Model screenshots and architecture diagram
- [ ] Component validation: motor efficiency map, inverter loss curve, generator efficiency, battery OCV vs. SOC
- [ ] Genset fuel vs. DC power, best point marked
- [ ] 2 controllers × 2 cycles: SOC, engine on/off, operating points on the BSFC map
- [ ] Baseline energy flow
- [ ] Design-space plots with the feasible region marked
- [ ] Final powertrain specification and control strategy
