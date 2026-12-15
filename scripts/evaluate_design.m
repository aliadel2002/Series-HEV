function D = evaluate_design(P, W, ctls)
% Performance checks and fuel economy of one design.

if nargin < 3 || isempty(ctls), ctls = struct('th', P.ctl.th, 'lf', P.ctl.lf); end
sw = struct('dSOC_max', 0.05, 'grade_genset_only', true);
if isfield(P, 'sweep'), sw = P.sweep; end
if isfield(P, 'massmodel') && P.massmodel.on, [P, W] = apply_mass_model(P, W); end
D.m = P.m;

% Static checks
M = P.mot;  B = P.bat;
V_bus = interp1(B.SOC_bp, B.OCV_tb, B.SOC_min);
k_aer = 0.5 * P.rho * P.Cd * P.A;
D.v_max_kmh = M.w_max * P.r / P.G * 3.6;

v = P.v_max_kmh / 3.6;
[D.P_dc_top, ok_m, rT_top] = steady_dc(P.Cr*P.m*P.g + k_aer*v^2, v, P, V_bus);
D.ok_top = D.v_max_kmh >= P.v_max_kmh - 1e-9 && ok_m && D.P_dc_top <= P.gs.P_dc_rated;

a = deg2rad(P.grade_deg);  v = P.v_grade_kmh / 3.6;
F = P.Cr*P.m*P.g*cos(a) + P.m*P.g*sin(a) + k_aer*v^2;
[D.P_dc_grade, ok_m, rT_grade] = steady_dc(F, v, P, V_bus);
D.P_bat_dis = bat_discharge_limit(B.SOC_min, B);
D.P_dc_avail = P.gs.P_dc_rated + D.P_bat_dis;
P_grade_supply = D.P_dc_avail;
if sw.grade_genset_only, P_grade_supply = P.gs.P_dc_rated; end
D.ok_grade = ok_m && D.P_dc_grade <= P_grade_supply;

D.t60 = accel_time_dc(P, D.P_dc_avail, V_bus, k_aer);
D.ok_acc = D.t60 <= P.t0_60_max;
D.ok_static = D.ok_acc && D.ok_top && D.ok_grade;
D.g_static = [min(D.t60, 60) - P.t0_60_max; (D.P_dc_top - P.gs.P_dc_rated) / 1e3; ...
              P.v_max_kmh - D.v_max_kmh; rT_top - 1; (D.P_dc_grade - P_grade_supply) / 1e3; rT_grade - 1];

% Drive cycles, per controller
names = fieldnames(ctls);
for i = 1:numel(names)
    Ru = simulate_series(W.UDDS,  P, ctls.(names{i}));
    Rh = simulate_series(W.HWFET, P, ctls.(names{i}));
    C.mpg_u   = Ru.mpg;       C.mpg_h   = Rh.mpg;       C.mpg   = combine(Ru.mpg, Rh.mpg);
    C.mpg_c_u = Ru.mpg_corr;  C.mpg_c_h = Rh.mpg_corr;  C.mpg_c = combine(Ru.mpg_corr, Rh.mpg_corr);
    C.dSOC_u  = Ru.dSOC;      C.dSOC_h  = Rh.dSOC;
    C.SOC_min = min(Ru.SOC_min, Rh.SOC_min);  C.SOC_max = max(Ru.SOC_max, Rh.SOC_max);
    C.unmet_s = Ru.short_power_s + Rh.short_power_s;
    C.starts_u = Ru.n_starts;  C.starts_h = Rh.n_starts;
    C.ok_cycle = C.unmet_s == 0 && C.SOC_min >= B.SOC_min - 1e-9 && C.SOC_max <= B.SOC_max + 1e-9;
    C.ok_cs    = abs(C.dSOC_u) <= sw.dSOC_max && abs(C.dSOC_h) <= sw.dSOC_max;
    C.ok       = D.ok_static && C.ok_cycle && C.ok_cs;
    C.g = [C.unmet_s; B.SOC_min - C.SOC_min; C.SOC_max - B.SOC_max; ...
           abs(C.dSOC_u) - sw.dSOC_max; abs(C.dSOC_h) - sw.dSOC_max];
    D.(names{i}) = C;
end
end

function m = combine(m_city, m_hwy)
% Combined MPG from city and highway MPG.
m = 1 / (0.55 / m_city + 0.45 / m_hwy);
end

function [P_dc, ok, r_T] = steady_dc(F, v, P, V_bus)
% DC bus power to hold a steady speed.
M = P.mot;
w = v * P.G / P.r;
T = F * P.r / P.G / P.eta_fd;
r_T = T / min(M.T_cont, M.P_cont / w);
ok = w <= M.w_max * (1 + 1e-9) && r_T <= 1 + 1e-9;
P_dc = inverter_dc(machine_power(T, w, M), V_bus, P.inv, T / M.kt);
end

function [P, W] = apply_mass_model(P, W)
% Vehicle mass from the component sizes.
K = P.massmodel;
m = P.m + K.kg_per_kWh_bat * (P.bat.E_kWh - K.ref.E_bat_kWh) ...
        + K.kg_per_kW_em   * (P.mot.P_pk - K.ref.P_mot_W) / 1e3 ...
        + K.kg_per_kW_eng  * (P.gs.P_eng_max - K.ref.P_eng_W) / 1e3 ...
        + K.kg_per_kW_em   * (P.gs.gen.P_pk - K.ref.P_gen_W) / 1e3;
for c = {'UDDS', 'HWFET'}
    w = W.(c{1});
    w.F_trac = w.F_aero + (m / P.m) * (w.F_roll + w.F_acc + w.F_grad);
    W.(c{1}) = w;
end
P.m = m;
end

function P_dis = bat_discharge_limit(SOC, B)
% Maximum battery discharge power.
Voc = interp1(B.SOC_bp, B.OCV_tb, SOC);
P_dis = min((Voc - B.R_dis * B.I_max_dis) * B.I_max_dis, Voc^2 / (4 * B.R_dis));
end

function t60 = accel_time_dc(P, P_dc_max, V_bus, k_aer)
% Time from 0 to 60 mph.
M = P.mot;  dt = 5e-3;  v60 = 60 * P.mph2ms;
F_adh = P.mu * P.w_drive * P.m * P.g;
T_adh = F_adh * P.r / (P.G * P.eta_fd);
pdc = @(T, w) inverter_dc(machine_power(T, w, M), V_bus, P.inv, T / M.kt);
v = 0;  t = 0;  t60 = Inf;
while t < 60
    w = v * P.G / P.r;
    if w > M.w_max, T = 0; else, T = min([M.T_pk, M.P_pk / max(w, 1e-6), T_adh]); end
    if T > 0 && pdc(T, w) > P_dc_max
        lo = 0;  hi = T;
        for it = 1:30
            mid = (lo + hi) / 2;
            if pdc(mid, w) > P_dc_max, hi = mid; else, lo = mid; end
        end
        T = lo;
    end
    acc = (T * P.G / P.r * P.eta_fd - P.Cr*P.m*P.g - k_aer*v^2) / (P.delta * P.m);
    if acc <= 0, return; end
    if v + acc * dt >= v60, t60 = t + (v60 - v) / acc; return; end
    v = v + acc * dt;  t = t + dt;
end
end
