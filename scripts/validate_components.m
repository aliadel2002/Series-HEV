function validate_components(sel)
%VALIDATE_COMPONENTS  Run the Simscape test circuits and compare them with the map-based models.
%
%   validate_components            all four circuits
%   validate_components('battery') one of 'battery', 'rectifier', 'inverter', 'pmsm'
%
%   Circuits: models/bench_*.slx (built by scripts/build_benches.m).
%   Outputs:  results/val_<name>.png, results/val_<name>.csv, results/model_bench_<name>.png

if nargin < 1, sel = 'all'; end
root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
addpath(fullfile(root, 'models'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
V_nom = interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5);

if any(strcmp(sel, {'all', 'battery'})),   val_battery(P, resDir);          end
if any(strcmp(sel, {'all', 'rectifier'})), val_rectifier(P, V_nom, resDir); end
if any(strcmp(sel, {'all', 'inverter'})),  val_inverter(P, V_nom, resDir);  end
if any(strcmp(sel, {'all', 'pmsm'})),      val_pmsm(P, V_nom, resDir);      end
end

%% ======================================================================
function val_battery(P, resDir)
mdl = 'bench_battery';  load_system(mdl);
BT = P.bat;  BT.SOC0 = 0.8;  BT.dt = 0.1;  BT.t_end = 2400;
% discharge pulse, charge pulse, then 1C discharge (current + = discharge)
I_d = round(0.9 * BT.I_max_dis);  I_c = round(0.9 * BT.I_max_ch);
BT.Iprof = [0 0; 10 I_d; 40 0; 60 -I_c; 90 0; 120 BT.Q_Ah];
in  = Simulink.SimulationInput(mdl).setVariable('BT', BT);
tic; out = sim(in); t_run = toc;
t = out.Vt.Time;  Vs = out.Vt.Data(:);  Ss = out.SOC.Data(:);  I = out.I.Data(:);
% map model: Coulomb counting + R_int, same current
Sm = zeros(size(t));  Sm(1) = BT.SOC0;
for k = 1:numel(t) - 1, Sm(k+1) = Sm(k) - BT.eta_coul * I(k) * (t(k+1) - t(k)) / (3600 * BT.Q_Ah); end
R_I = BT.R_ch + (BT.R_dis - BT.R_ch) * (I >= 0);
Vm = interp1(BT.SOC_bp, BT.OCV_tb, min(max(Sm, 0), 1)) - R_I .* I;
% battery_current must return the circuit current for the circuit's terminal power
Ic = battery_current(Vs .* I, Ss, BT);
eV = Vm - Vs;  eS = 100 * (Sm - Ss);
R = table(["max |V_map - V_sim|"; "rms V_map - V_sim"; "max |SOC_map - SOC_sim|"; ...
           "max |I(P) - I_sim| (battery_current)"; "SOC at end (circuit)"; "circuit run time"], ...
    [max(abs(eV)); rms(eV); max(abs(eS)); max(abs(Ic - I)); 100 * Ss(end); t_run], ...
    ["V"; "V"; "% SOC"; "A"; "%"; "s"], 'VariableNames', {'Quantity', 'Value', 'Unit'});
writetable(R, fullfile(resDir, 'val_battery.csv'));  disp(R);

f = figure('Visible', 'off', 'Position', [100 100 1000 650]); setLight(f);
tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact');
nexttile([1 2]); plot(t, I, 'k', 'LineWidth', 1.2); grid on; ylabel('Current [A]');
title(sprintf('Current profile: +%d A pulse, -%d A (charge) pulse, then 1C discharge', I_d, I_c));
nexttile; plot(t, Vs, 'LineWidth', 2.2); hold on; plot(t, Vm, '--', 'LineWidth', 1.4); grid on;
ylabel('Terminal voltage [V]'); legend('Simscape circuit', 'Map model', 'Location', 'southwest');
nexttile; plot(t, Vs, 'LineWidth', 2.2); hold on; plot(t, Vm, '--', 'LineWidth', 1.4); grid on; xlim([0 130]);
ylabel('Terminal voltage [V]'); title('Pulses (zoom)');
nexttile; plot(t, 100 * Ss, 'LineWidth', 2.2); hold on; plot(t, 100 * Sm, '--', 'LineWidth', 1.4); grid on;
ylabel('SOC [%]'); xlabel('Time [s]');
nexttile; plot(t, eV, 'LineWidth', 1.2); grid on; ylabel('V_{map} - V_{sim} [V]'); xlabel('Time [s]');
title(tl, sprintf('Battery: Simscape Battery (Table-Based) vs map model (%.0f kWh, %.1f Ah, R_{dis} = %.3f \\Omega)', ...
    BT.E_kWh, BT.Q_Ah, BT.R_dis));
exportgraphics(f, fullfile(resDir, 'val_battery.png'), 'Resolution', 150); close(f);
shot(mdl, resDir);
end

%% ======================================================================
function val_rectifier(P, V_nom, resDir)
mdl = 'bench_rectifier';  load_system(mdl);
RC = P.rect;  RC.Ron = 1e-4;  RC.Rs = 0.01;  RC.Ls = 0.1e-3;  RC.Vdc = V_nom;
RC.f = 3300 / 60 * 4;  RC.dt = 2e-6;  RC.shift = 0;  RC.t_end = 12 / RC.f;
w = 2*pi*RC.f;
P_target = [5 10 20 30 40] * 1e3;
rows = [];
for P_t = P_target
    I_t  = P_t / RC.Vdc;
    V_LL = (RC.Vdc + 2*RC.V_F + (3*w*RC.Ls/pi + 2*RC.Rs) * I_t) / (3*sqrt(2)/pi);
    RC.amp = V_LL * sqrt(2/3);
    out = sim(Simulink.SimulationInput(mdl).setVariable('RC', RC));
    t = out.tout;  Y = out.Y;  win = t >= t(end) - 4 / RC.f;          % last 4 electrical cycles
    P_in  = mean(sum(Y(win, 1:3) .* Y(win, 4:6), 2));
    I_dc  = mean(Y(win, 7));
    P_dc  = RC.Vdc * I_dc;
    [P_dc_map, I_dc_map, L_map] = rectifier_dc(P_in, RC.Vdc, RC);
    rows = [rows; P_in, P_dc, P_in - P_dc, I_dc, P_dc_map, L_map, I_dc_map]; %#ok<AGROW>
end
T = array2table(rows, 'VariableNames', {'P_ac_W', 'P_dc_sim_W', 'loss_sim_W', 'I_dc_sim_A', 'P_dc_map_W', 'loss_map_W', 'I_dc_map_A'});
T.loss_error_pct = 100 * (T.loss_map_W - T.loss_sim_W) ./ T.loss_sim_W;
T.eff_sim_pct = 100 * T.P_dc_sim_W ./ T.P_ac_W;  T.eff_map_pct = 100 * T.P_dc_map_W ./ T.P_ac_W;
writetable(T, fullfile(resDir, 'val_rectifier.csv'));  disp(T);

f = figure('Visible', 'off', 'Position', [100 100 1000 380]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on; grid on; box on;
Ig = linspace(0, 1.1 * max(T.I_dc_sim_A), 50);
plot(Ig, 2 * RC.V_F * Ig, 'k-', 'LineWidth', 1.5);
plot(T.I_dc_sim_A, T.loss_sim_W, 'o', 'MarkerSize', 8, 'LineWidth', 1.5);
xlabel('DC current [A]'); ylabel('Bridge loss [W]'); legend('Map: 2 V_F I_{dc}', 'Simscape diode bridge', 'Location', 'northwest');
title('Rectifier loss');
nexttile; hold on; grid on; box on;
plot(T.P_ac_W / 1e3, T.eff_map_pct, 'k-s', 'LineWidth', 1.5);
plot(T.P_ac_W / 1e3, T.eff_sim_pct, 'o', 'MarkerSize', 8, 'LineWidth', 1.5);
xlabel('Generator AC power [kW]'); ylabel('Rectifier efficiency [%]'); legend('Map', 'Simscape', 'Location', 'southeast'); ylim([99 100]);
title(sprintf('V_{dc} = %.0f V, V_F = %.1f V', RC.Vdc, RC.V_F));
exportgraphics(f, fullfile(resDir, 'val_rectifier.png'), 'Resolution', 150); close(f);
shot(mdl, resDir);
end

%% ======================================================================
function val_inverter(P, V_nom, resDir)
mdl = 'bench_inverter';  load_system(mdl);
IV = P.inv;  IV.Vdc = V_nom;  IV.Ron = 1e-4;  IV.f = 200;  IV.R = 0.5;  IV.L = 0.2e-3;
IV.dt = 1e-6;  IV.t_end = 10 / IV.f;
m_list = [0.2 0.4 0.6 0.8 1.0];
rows = [];
for m = m_list
    IV.m = m;
    tic; out = sim(Simulink.SimulationInput(mdl).setVariable('IV', IV)); t_run = toc;
    t = out.tout;  Y = out.Y;  win = t >= t(end) - 4 / IV.f;
    P_load = IV.R * mean(sum(Y(win, 1:3).^2, 2));
    I_dc   = mean(Y(win, 4));
    P_dc   = IV.Vdc * I_dc;
    I_pk   = sqrt(2) * sqrt(mean(Y(win, 1).^2));
    % map conduction term (the circuit's switches are ideal, no switching energy)
    [~, ~, L_full_map, L_phase] = inverter_dc(P_load, IV.Vdc, IV, I_pk);
    L_cond_map = 2 * IV.V_on * P_load / (IV.Vdc - 2*IV.V_on);   % Lecture 29 form, for comparison
    rows = [rows; m, P_load, P_dc, P_dc - P_load, I_dc, I_pk, L_cond_map, L_phase, L_full_map, t_run]; %#ok<AGROW>
end
T = array2table(rows, 'VariableNames', {'m', 'P_ac_W', 'P_dc_W', 'loss_sim_W', 'I_dc_A', 'I_pk_A', ...
    'loss_L29_W', 'loss_map_W', 'loss_map_with_switching_W', 'run_s'});
T.L29_error_pct = 100 * (T.loss_L29_W - T.loss_sim_W) ./ T.loss_sim_W;
T.map_error_pct = 100 * (T.loss_map_W - T.loss_sim_W) ./ T.loss_sim_W;
writetable(T, fullfile(resDir, 'val_inverter.csv'));  disp(T);

f = figure('Visible', 'off', 'Position', [100 100 1000 380]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on; grid on; box on;
plot(T.P_ac_W / 1e3, T.loss_sim_W, 'o', 'MarkerSize', 8, 'LineWidth', 1.5);
plot(T.P_ac_W / 1e3, T.loss_L29_W, 'k-s', 'LineWidth', 1.4);
plot(T.P_ac_W / 1e3, T.loss_map_W, 'r--^', 'LineWidth', 1.2);
xlabel('AC output power [kW]'); ylabel('Conduction loss [W]');
legend('Simscape IGBT bridge (PWM)', 'Lecture 29: 2 V_{on} I_{dc}', 'Map: (6/\pi) V_{on} I_{pk}', 'Location', 'northwest');
title(sprintf('Inverter conduction loss, V_{on} = %g V, V_{dc} = %.0f V', IV.V_on, IV.Vdc));
nexttile; hold on; grid on; box on;
plot(T.P_ac_W / 1e3, 100 * T.P_ac_W ./ T.P_dc_W, 'o-', 'LineWidth', 1.5);
plot(T.P_ac_W / 1e3, 100 * T.P_ac_W ./ (T.P_ac_W + T.loss_map_W), 'r--^', 'LineWidth', 1.4);
plot(T.P_ac_W / 1e3, 100 * T.P_ac_W ./ (T.P_ac_W + T.loss_L29_W), 'k-s', 'LineWidth', 1.4);
xlabel('AC output power [kW]'); ylabel('Efficiency, conduction only [%]'); legend('Simscape', 'Map', 'Lecture 29', 'Location', 'southeast');
title('R-L load, 200 Hz, 10 kHz sine-triangle PWM');
exportgraphics(f, fullfile(resDir, 'val_inverter.png'), 'Resolution', 150); close(f);
shot(mdl, resDir);
end

%% ======================================================================
function val_pmsm(P, V_nom, resDir)
mdl = 'bench_pmsm';  load_system(mdl);
M  = P.mot;
PM.p   = M.p;  PM.psi = M.psi;                              % same constants as the map model (make_machine)
kt     = M.kt;                                              % torque constant (i_d = 0) [N m/A]
PM.Rs  = M.kc * kt^2 / 1.5;                                 % 1.5 Rs iq^2 = kc T^2
PM.L   = 0.3e-3;  PM.J = 0.05;  PM.dt = 1e-5;
pts = [300 1500; 150 4000; 60 7000; 20 5600; -100 3000; -50 6000; -300 1500];   % [shaft torque N m, rpm]
rows = [];
for k = 1:size(pts, 1)
    T  = pts(k, 1);  w = pts(k, 2) * 2*pi/60;
    PM.w  = w;
    PM.Tf = M.ki + M.kw * w^2 + M.P0 / w;                   % speed-dependent losses as a friction torque
    iq = (T + PM.Tf) / kt;  we = PM.p * w;
    vd = -we * PM.L * iq;  vq = PM.Rs * iq + we * PM.psi;
    PM.amp = hypot(vd, vq);  PM.shift = rad2deg(atan2(vq, vd)) + 90;  PM.f = we / (2*pi);
    PM.t_end = 0.06 + round(0.04 * PM.f) / PM.f;
    out = sim(Simulink.SimulationInput(mdl).setVariable('PM', PM));
    t = out.tout;  Y = out.Y;  win = t >= t(end) - round(0.04 * PM.f) / PM.f;
    P_el  = mean(sum(Y(win, 1:3) .* Y(win, 4:6), 2));       % power into the machine terminals
    T_sen = mean(Y(win, 7));
    P_map = machine_power(T, w, M);
    rows = [rows; T, pts(k, 2), T_sen, P_el, P_map, T * w, PM.amp, iq]; %#ok<AGROW>
end
R = array2table(rows, 'VariableNames', {'T_target_Nm', 'n_rpm', 'T_sensor_Nm', 'P_elec_sim_W', 'P_elec_map_W', ...
    'P_shaft_W', 'V_phase_pk_V', 'i_q_A'});
R.loss_sim_W = R.P_elec_sim_W - R.P_shaft_W;   R.loss_map_W = R.P_elec_map_W - R.P_shaft_W;
R.P_error_pct = 100 * (R.P_elec_map_W - R.P_elec_sim_W) ./ abs(R.P_elec_sim_W);
writetable(R, fullfile(resDir, 'val_pmsm.csv'));  disp(R);
fprintf('PMSM bench: p = %d, psi = %.4f Wb, Rs = %.4f ohm, L = %.1f mH, kt = %.3f N m/A\n', ...
    PM.p, PM.psi, PM.Rs, PM.L * 1e3, kt);

f = figure('Visible', 'off', 'Position', [100 100 1000 400]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on; grid on; box on; axis equal;
lim = [-1.1 1.1] * max(abs([R.P_elec_sim_W; R.P_elec_map_W])) / 1e3;
plot(lim, lim, 'k:');
plot(R.P_elec_sim_W / 1e3, R.P_elec_map_W / 1e3, 'o', 'MarkerSize', 8, 'LineWidth', 1.5);
xlim(lim); ylim(lim); xlabel('Simscape PMSM electrical power [kW]'); ylabel('Map electrical power [kW]');
title('Terminal power, motoring (+) and generating (-)');
nexttile; hold on; grid on; box on;
lbl = compose('%+.0f N m\n%.0f rpm', R.T_target_Nm, R.n_rpm);
bar(categorical(lbl, lbl), [R.loss_sim_W, R.loss_map_W] / 1e3);
ylabel('Machine loss [kW]'); legend('Simscape', 'Map', 'Location', 'northwest'); title('Loss at each test point');
exportgraphics(f, fullfile(resDir, 'val_pmsm.png'), 'Resolution', 150); close(f);
shot(mdl, resDir);
end

%% ====================== helpers ======================
function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end

function shot(mdl, resDir)
try
    open_system(mdl);
    print(['-s' mdl], '-dpng', '-r150', fullfile(resDir, ['model_' mdl '.png']));
catch e
    warning('validate_components:shot', 'Screenshot of %s failed: %s', mdl, e.message);
end
close_system(mdl, 0);
end
