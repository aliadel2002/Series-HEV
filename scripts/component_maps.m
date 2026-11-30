%COMPONENT_MAPS  Stand-alone checks of the component models (handout Track B step 2).
%
%   Motor efficiency map (both quadrants), inverter loss vs current, generator efficiency
%   map, rectifier loss, battery OCV(SOC) and voltage response to a current step, and the
%   motor + inverter energy on each drive cycle.
%   Outputs: results/comp_*.png, results/component_summary.csv
%   Needs results/wheel_demand_*.mat (scripts/run_road_load.m).

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
rpm  = @(w) w * 60 / (2*pi);
V_nom = interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5);      % bus voltage at 50 % SOC (342 V)

%% ---- 1. Cycle operating points on the motor shaft ----
cyc_names = {'UDDS', 'HWFET'};  OP = struct();
for c = 1:2
    W  = load(fullfile(resDir, sprintf('wheel_demand_%s.mat', cyc_names{c})));
    F  = W.F_trac;  F(W.v <= 0.05) = 0;                % no traction force at standstill
    w  = W.v * P.G / P.r;
    T  = F * P.r / P.G;
    T(F > 0) = T(F > 0) / P.eta_fd;                    % motoring: driveline losses added
    T(F < 0) = T(F < 0) * P.eta_fd;                    % braking: driveline losses subtracted
    OP.(cyc_names{c}) = struct('w', w, 'T', T, 'dt', W.dt, 'd_km', sum(W.v) * W.dt / 1e3);
end

%% ---- 2. Motor efficiency map, both quadrants ----
M  = P.mot;
wv = linspace(1, M.w_max, 300);  Tv = linspace(-M.T_pk, M.T_pk, 301);
[WW, TT] = meshgrid(wv, Tv);
[Pe, ~, Tl] = machine_power(TT, WW, M);
Pm  = TT .* WW;
ETA = nan(size(TT));
mo = TT > 0;  ge = TT < 0;
ETA(mo) = Pm(mo) ./ Pe(mo);                            % motoring: shaft / electrical
ETA(ge) = Pe(ge) ./ Pm(ge);                            % generating: electrical / shaft
ETA(abs(TT) > Tl) = NaN;  ETA(ETA <= 0) = NaN;
ETA = 100 * ETA;

eta_at = @(T, w, Mx) 100 * (T .* w) ./ machine_power(T, w, Mx);
eta_pk = max(ETA(mo), [], 'omitnan');
[ip, jp] = find(ETA == eta_pk & mo, 1);
eta_corner = eta_at(M.T_pk, M.w_b, M);
eta_maxspd = eta_at(M.P_pk / M.w_max, M.w_max, M);
% HWFET-like cruise: 26 m/s flat
v_cr = 26;  F_cr = P.Cr*P.m*P.g + 0.5*P.rho*P.Cd*P.A*v_cr^2;
w_cr = v_cr * P.G / P.r;  T_cr = F_cr * P.r / P.G / P.eta_fd;
eta_cr = eta_at(T_cr, w_cr, M);
M6 = M;  M6.kw = M.kw_P6;                              % pure P6 windage scaling
eta_cr_P6 = eta_at(T_cr, w_cr, M6);
eta_maxspd_P6 = eta_at(M.P_pk / M.w_max, M.w_max, M6);

f = figure('Visible', 'off', 'Position', [100 100 950 650]); setLight(f); hold on; box on;
lv = [70 75 80 85 88 90 92 93 94 95 96 97];
[C, h] = contourf(rpm(WW), TT, ETA, lv, 'LineColor', [0.3 0.3 0.3], 'LineWidth', 0.4);
clabel(C, h, [80 88 92 94 96], 'FontSize', 8);
colormap(parula); cb = colorbar; cb.Label.String = 'Efficiency [%]'; clim([70 97]);
plot(rpm(wv),  min(M.T_pk, M.P_pk ./ wv), 'k-', 'LineWidth', 2);
plot(rpm(wv), -min(M.T_pk, M.P_pk ./ wv), 'k-', 'LineWidth', 2);
plot(rpm(wv),  min(M.T_cont, M.P_cont ./ wv), 'k--', 'LineWidth', 1.1);
plot(rpm(wv), -min(M.T_cont, M.P_cont ./ wv), 'k--', 'LineWidth', 1.1);
plot(rpm(OP.UDDS.w(1:5:end)),  OP.UDDS.T(1:5:end),  '.', 'Color', [0.85 0.1 0.1], 'MarkerSize', 3);
plot(rpm(OP.HWFET.w(1:5:end)), OP.HWFET.T(1:5:end), '.', 'Color', [1 1 1], 'MarkerSize', 3);
plot(rpm(M.w_b), M.T_pk, 'ks', 'MarkerFaceColor', 'y', 'MarkerSize', 9);
text(rpm(M.w_b) + 150, M.T_pk - 18, sprintf('rated corner: %.0f kW, %.0f N m, %.1f %%', ...
    M.P_pk/1e3, M.T_pk, eta_corner), 'FontSize', 9, 'FontWeight', 'bold');
plot(rpm(wv(jp)), Tv(ip), 'kp', 'MarkerFaceColor', 'w', 'MarkerSize', 11);
text(rpm(wv(jp)) + 150, Tv(ip) + 14, sprintf('peak %.1f %%', eta_pk), 'FontSize', 9, 'FontWeight', 'bold');
yline(0, 'k-');
text(6500,  0.75*M.T_pk, 'Motoring', 'FontWeight', 'bold', 'FontSize', 12);
text(6500, -0.75*M.T_pk, 'Generating (regen)', 'FontWeight', 'bold', 'FontSize', 12);
xlabel('Motor speed [rpm]'); ylabel('Motor torque [N m]');
title(sprintf('Traction motor efficiency map (%.0f kW peak, %.0f kW continuous); dots: UDDS red, HWFET white', ...
    M.P_pk/1e3, M.P_cont/1e3));
xlim([0 M.n_max]); ylim([-1.05 1.05] * M.T_pk);
exportgraphics(f, fullfile(resDir, 'comp_motor_map.png'), 'Resolution', 150); close(f);

%% ---- 3. Inverter loss vs motor torque ----
% conduction uses the phase current I_pk = |T|/k_t; switching scales with I_dc
Tq = linspace(1, M.T_pk, 200);
inv_at = @(T, w) inverter_dc(machine_power(T, w, M), V_nom, P.inv, abs(T) / M.kt);
[~, ~, Pl_b, Pc_b, Ps_b] = inv_at(Tq, M.w_b);
[~, Idc_pk, Pl_pk] = inv_at(M.T_pk, M.w_b);                 % motor at rated corner
[~, ~, Pl_cr] = inv_at(T_cr, w_cr);  Pe_cr = machine_power(T_cr, w_cr, M);
eta_inv_cr = 100 * Pe_cr / (Pe_cr + Pl_cr);
f = figure('Visible', 'off', 'Position', [100 100 950 400]); setLight(f);
tli = tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
title(tli, sprintf('Traction inverter, V_{dc} = %.0f V, f_{sw} = 10 kHz', V_nom));
nexttile; hold on; grid on; box on;
plot(Tq, Pc_b / 1e3, 'LineWidth', 1.4); plot(Tq, Ps_b / 1e3, 'LineWidth', 1.4); plot(Tq, Pl_b / 1e3, 'k', 'LineWidth', 2);
plot(M.T_pk, Pl_pk / 1e3, 'ro', 'MarkerFaceColor', 'r');
text(M.T_pk - 15, Pl_pk/1e3 + 0.05, sprintf('rated corner: %.0f A dc, %.2f kW', Idc_pk, Pl_pk/1e3), ...
    'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'right', 'FontSize', 9);
legend('Conduction (6/\pi)V_{on}I_{pk}', 'Switching (10 kHz)', 'Total', 'Location', 'southeast');
xlabel('Motor torque [N m]'); ylabel('Inverter loss [kW]'); ylim([0 3.6]);
title(sprintf('Loss at base speed (%.0f rpm)', rpm(M.w_b)));
nexttile; hold on; grid on; box on;
for n = [1000 2375 5000 9000]
    wn = n * 2*pi/60;  Tn = Tq(Tq <= min(M.T_pk, M.P_pk / wn));
    [Pd_n, ~, ~] = inv_at(Tn, wn);  Pe_n = machine_power(Tn, wn, M);
    plot(Tn, 100 * Pe_n ./ Pd_n, 'LineWidth', 1.5, 'DisplayName', sprintf('%.0f rpm', n));
end
legend('Location', 'southeast'); xlabel('Motor torque [N m]'); ylabel('Inverter efficiency [%]'); ylim([90 100]);
title('Efficiency vs torque at four speeds');
exportgraphics(f, fullfile(resDir, 'comp_inverter.png'), 'Resolution', 150); close(f);

%% ---- 4. Generator efficiency map and rectifier ----
G = P.gen;
wg = linspace(100, G.w_max, 250);  Tg = linspace(0, G.T_pk, 200);
[WG, TG] = meshgrid(wg, Tg);
[PeG, ~, TlG] = machine_power(-TG, WG, G);             % generating: shaft torque negative
ETAG = 100 * PeG ./ (-TG .* WG);
ETAG(TG > TlG | ETAG <= 0) = NaN;
eta_gen_rated = 100 * machine_power(-G.T_pk, G.w_b, G) / (-G.P_pk);
P_gen_ac = -machine_power(-G.T_pk, G.w_b, G);
[P_rect_dc, ~, P_rect_loss] = rectifier_dc(P_gen_ac, V_nom, P.rect);
eta_rect = 100 * P_rect_dc / P_gen_ac;
f = figure('Visible', 'off', 'Position', [100 100 900 600]); setLight(f); hold on; box on;
[C, h] = contourf(rpm(WG), TG, ETAG, [70 80 85 88 90 92 93 94 95 96 97], 'LineColor', [0.3 0.3 0.3], 'LineWidth', 0.4);
clabel(C, h, [85 90 93 95 96], 'FontSize', 8);
colormap(parula); cb = colorbar; cb.Label.String = 'Generator efficiency [%]'; clim([70 97]);
plot(rpm(wg), min(G.T_pk, G.P_pk ./ wg), 'k-', 'LineWidth', 2);
plot(rpm(G.w_b), G.T_pk, 'ks', 'MarkerFaceColor', 'y', 'MarkerSize', 9);
text(rpm(G.w_b) + 600, G.T_pk * 0.97, sprintf(['rated: %.0f kW, %.0f N m\n\\eta_{gen} = %.1f %%, ' ...
    '\\eta_{rect} = %.2f %%'], G.P_pk/1e3, G.T_pk, eta_gen_rated, eta_rect), 'FontSize', 9, 'FontWeight', 'bold', ...
    'BackgroundColor', 'w', 'EdgeColor', 'k', 'VerticalAlignment', 'top');
xlabel('Generator (engine) speed [rpm]'); ylabel('Braking torque on the engine shaft [N m]');
title(sprintf('Generator efficiency map (%.0f kW, placeholder rating until step 4)', G.P_pk/1e3));
xlim([rpm(100) G.n_max]); ylim([0 1.05 * G.T_pk]);
exportgraphics(f, fullfile(resDir, 'comp_generator_map.png'), 'Resolution', 150); close(f);

%% ---- 5. Battery: OCV(SOC) and response to a current step ----
B = P.bat;
dt = 0.1;  t = (0:dt:60)';  I_step = 10 * B.Q_Ah;      % 10C discharge from t = 10 s to 40 s
I_cmd = I_step * (t >= 10 & t < 40);
SOC = zeros(size(t));  SOC(1) = 0.6;  Vt = zeros(size(t));  Voc = Vt;
for k = 1:numel(t)
    Voc(k) = interp1(B.SOC_bp, B.OCV_tb, SOC(k));
    Vt(k)  = Voc(k) - B.R_dis * I_cmd(k);
    if k < numel(t), SOC(k+1) = SOC(k) - B.eta_coul * I_cmd(k) * dt / (3600 * B.Q_Ah); end
end
% check battery_current against the step: the same terminal power must return the same current
[I_chk, ~, ~, ok_chk] = battery_current(Vt(t == 20) * I_step, SOC(t == 20), B);
socs = linspace(0, 1, 201);  Vs = interp1(B.SOC_bp, B.OCV_tb, socs);
Pdis_max = arrayfun(@(s) battery_power_limit(s, B,  1), socs);
Pchg_max = arrayfun(@(s) battery_power_limit(s, B, -1), socs);

f = figure('Visible', 'off', 'Position', [100 100 1000 380]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on; grid on; box on;
plot(100 * socs, Vs, 'k', 'LineWidth', 1.8); plot(100 * B.SOC_bp, B.OCV_tb, 'ko', 'MarkerFaceColor', 'w');
xregion(100 * B.SOC_min, 100 * B.SOC_max, 'FaceColor', [0.3 0.7 0.3], 'FaceAlpha', 0.12);
xlabel('SOC [%]'); ylabel('Open-circuit voltage [V]');
yyaxis right; plot(100 * socs, Pdis_max / 1e3, '-', 'LineWidth', 1.2); plot(100 * socs, Pchg_max / 1e3, '--', 'LineWidth', 1.2);
ylabel('Power limit [kW]');
title(sprintf('%.0f kWh pack: OCV, window, power limits (%.1fC / %.1fC)', B.E_kWh, B.C_dis, B.C_ch));
legend('OCV', 'HW8 table', 'usable window', 'max discharge', 'max charge', 'Location', 'southoutside', 'NumColumns', 3);
nexttile; hold on; grid on; box on;
plot(t, Voc, 'k--', 'LineWidth', 1.2); plot(t, Vt, 'b', 'LineWidth', 1.6);
dV = B.R_dis * I_step;
text(11, Vt(t == 20) - 3, sprintf('\\DeltaV = I R_{dis} = %.0f A \\times %.3f \\Omega = %.1f V', ...
    I_step, B.R_dis, dV), 'VerticalAlignment', 'top');
xlabel('Time [s]'); ylabel('Voltage [V]'); legend('V_{oc}(SOC)', 'Terminal V_t', 'Location', 'northeast');
title(sprintf('%.0f A (10C) discharge step from SOC = 60 %%', I_step));
ylim([floor(min(Vt) / 10) * 10 - 10, ceil(max(Voc) / 10) * 10 + 10]);
exportgraphics(f, fullfile(resDir, 'comp_battery.png'), 'Resolution', 150); close(f);

%% ---- 6. Motor + inverter energy on each cycle (no battery or friction-brake limits) ----
E = struct();
for c = 1:2
    o = OP.(cyc_names{c});
    Pe_c = machine_power(o.T, o.w, M);
    Pe_c(o.w == 0) = 0;
    Pdc_c = inverter_dc(Pe_c, V_nom, P.inv, abs(o.T) / M.kt);
    Pw_m = o.T .* o.w;
    E.(cyc_names{c}) = struct( ...
        'shaft_pos', sum(Pw_m(Pw_m > 0)) * o.dt / 3.6e6, 'shaft_neg', -sum(Pw_m(Pw_m < 0)) * o.dt / 3.6e6, ...
        'dc_pos', sum(Pdc_c(Pdc_c > 0)) * o.dt / 3.6e6, 'dc_neg', -sum(Pdc_c(Pdc_c < 0)) * o.dt / 3.6e6, ...
        'd_km', o.d_km);
end

%% ---- Summary ----
rows = { ...
    'Motor peak efficiency', eta_pk, '%';
    'Motor efficiency at rated corner (T_pk, w_b)', eta_corner, '%';
    'Motor efficiency at P_pk, w_max', eta_maxspd, '%';
    'Motor efficiency at P_pk, w_max (P6 windage)', eta_maxspd_P6, '%';
    'Motor efficiency at 26 m/s cruise', eta_cr, '%';
    'Motor efficiency at 26 m/s cruise (P6 windage)', eta_cr_P6, '%';
    'Motor cruise torque / speed at 26 m/s', T_cr, 'N m';
    'Motor loss coefficient kc', M.kc, 'W/(N m)^2';
    'Motor loss coefficient ki', M.ki, 'W/(rad/s)';
    'Motor loss coefficient kw (1 % windage at w_max)', M.kw, 'W/(rad/s)^3';
    'Motor loss coefficient kw (pure P6 scaling)', M.kw_P6, 'W/(rad/s)^3';
    'Motor constant loss P0', M.P0, 'W';
    'Motor torque constant k_t (p = 4, i_d = 0)', M.kt, 'N m/A';
    'Inverter efficiency at 26 m/s cruise', eta_inv_cr, '%';
    'Inverter loss at rated motor corner', Pl_pk / 1e3, 'kW';
    'Inverter DC current at rated motor corner', Idc_pk, 'A';
    'Generator efficiency at rated point', eta_gen_rated, '%';
    'Rectifier efficiency at rated generator power', eta_rect, '%';
    'Rectifier loss at rated generator power', P_rect_loss, 'W';
    'Battery capacity', B.Q_Ah, 'Ah';
    'Battery R_dis', B.R_dis, 'ohm';
    'Battery R_ch', B.R_ch, 'ohm';
    'Battery max discharge power at SOC 50 %', battery_power_limit(0.5, B, 1) / 1e3, 'kW';
    'Battery max charge power at SOC 50 %', -battery_power_limit(0.5, B, -1) / 1e3, 'kW';
    'Battery step check: battery_current returns I', I_chk, 'A';
    'UDDS shaft energy motoring', E.UDDS.shaft_pos, 'kWh';
    'UDDS shaft energy braking', E.UDDS.shaft_neg, 'kWh';
    'UDDS DC energy drawn (motor + inverter)', E.UDDS.dc_pos, 'kWh';
    'UDDS DC energy returned by regen (no limits)', E.UDDS.dc_neg, 'kWh';
    'HWFET shaft energy motoring', E.HWFET.shaft_pos, 'kWh';
    'HWFET shaft energy braking', E.HWFET.shaft_neg, 'kWh';
    'HWFET DC energy drawn (motor + inverter)', E.HWFET.dc_pos, 'kWh';
    'HWFET DC energy returned by regen (no limits)', E.HWFET.dc_neg, 'kWh';
    'UDDS net DC energy per km', (E.UDDS.dc_pos - E.UDDS.dc_neg) / E.UDDS.d_km * 1e3, 'Wh/km';
    'HWFET net DC energy per km', (E.HWFET.dc_pos - E.HWFET.dc_neg) / E.HWFET.d_km * 1e3, 'Wh/km'};
Tsum = cell2table(rows, 'VariableNames', {'Quantity', 'Value', 'Unit'});
writetable(Tsum, fullfile(resDir, 'component_summary.csv'));
disp(Tsum);
assert(ok_chk && abs(I_chk - I_step) < 1e-6, 'battery_current does not reproduce the step current');

%% ======================= local functions =======================
function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end

function P_lim = battery_power_limit(SOC, B, sgn)
% Terminal power at the current limit (sgn = +1 discharge, -1 charge), capped at V_oc^2/(4R).
Voc = interp1(B.SOC_bp, B.OCV_tb, SOC);
if sgn > 0, R = B.R_dis; I = B.I_max_dis; else, R = B.R_ch; I = -B.I_max_ch; end
P_lim = (Voc - R * I) * I;
if sgn > 0, P_lim = min(P_lim, Voc^2 / (4 * R)); end
end
