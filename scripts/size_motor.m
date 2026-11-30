%SIZE_MOTOR  Traction motor sizing for the series HEV (the motor alone drives the car).
%
%   Motor envelope: constant torque T_pk up to base speed w_b, constant power P_pk
%   from w_b to w_max (field weakening), w_b = w_max / x  (x = constant-power speed ratio).
%
%   Requirements (init_params.m):
%     1. 0-60 mph in <= P.t0_60_max      -> peak power P_pk (forward integration)
%     2. P.v_grade_kmh on P.grade_deg    -> continuous power P_cont
%     3. P.v_max_kmh sustained           -> max speed w_max and continuous power
%     4. Every UDDS / HWFET operating point inside the envelope
%   Outputs: results/motor_sizing_summary.csv, results/motor_*.png
%   Needs results/wheel_demand_*.mat (scripts/run_road_load.m).

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');

v60   = 60 * P.mph2ms;                       % 26.82 m/s
k_aer = 0.5 * P.rho * P.Cd * P.A;            % N/(m/s)^2
F_adh = P.mu * P.w_drive * P.m * P.g;        % traction (adhesion) limit at the wheels [N]
w_of_v = @(v) v * P.G / P.r;                 % motor speed [rad/s] from vehicle speed [m/s]

%% ---- Speed range: w_max from a rounded max motor speed covering P.v_max_kmh ----
v_top  = P.v_max_kmh / 3.6;
n_need = w_of_v(v_top) * 60 / (2*pi);                      % rpm needed at v_max
n_max  = ceil(n_need / 500) * 500;                         % rounded up to 500 rpm
w_max  = n_max * 2*pi/60;
v_wmax = w_max * P.r / P.G;

%% ---- 1. Minimum P_pk for 0-60 vs constant-power speed ratio x ----
x_list  = 2:0.5:6;
Ppk_req = arrayfun(@(x) min_power_for_t60(x, w_max, P, k_aer, F_adh, v60), x_list);

x_sel   = 4;                                               % typical PMSM field-weakening range
Ppk_min = interp1(x_list, Ppk_req, x_sel);
Ppk     = ceil(Ppk_min / 5e3) * 5e3;                       % rounded up to 5 kW
w_b     = w_max / x_sel;
Tpk     = Ppk / w_b;
[t60, tt, vv, adhLimited] = accel_time(Ppk, w_b, w_max, P, k_aer, F_adh, v60);

%% ---- 2-3. Continuous power: gradeability and top speed ----
a_g     = deg2rad(P.grade_deg);
v_g     = P.v_grade_kmh / 3.6;
F_g     = P.Cr*P.m*P.g*cos(a_g) + P.m*P.g*sin(a_g) + k_aer*v_g^2;
P_grade = F_g * v_g / P.eta_fd;                            % motor shaft power [W]
F_top   = P.Cr*P.m*P.g + k_aer*v_top^2;
P_top   = F_top * v_top / P.eta_fd;
Pcont   = ceil(max(P_grade, P_top) / 5e3) * 5e3;
Tcont   = Pcont / w_b;

%% ---- 4. Drive-cycle operating points (motor side) ----
cyc_names = {'UDDS', 'HWFET'};  OP = struct();
for c = 1:2
    W  = load(fullfile(resDir, sprintf('wheel_demand_%s.mat', cyc_names{c})));
    mv = W.v > 0.05;                                       % moving only (F_roll is not applied at standstill)
    F  = W.F_trac(mv);  w = w_of_v(W.v(mv));
    T  = zeros(size(F));
    T(F >= 0) = F(F >= 0) * P.r / P.G / P.eta_fd;          % motoring: losses add to the demand
    T(F <  0) = F(F <  0) * P.r / P.G * P.eta_fd;          % braking: losses reduce what reaches the motor
    Tenv = min(Tpk, Ppk ./ max(w, 1e-6));
    OP.(cyc_names{c}) = struct('w', w, 'T', T, 'Tenv', Tenv, ...
        'n_out', sum(abs(T) > Tenv), 'T_max', max(T), 'T_min', min(T), ...
        'P_max', max(T .* w), 'P_min', min(T .* w), 'w_max', max(w), ...
        'T_rms', sqrt(mean(T.^2)));
end

%% ---- Summary ----
S = table( ...
    ["0-60 mph time"; "Peak power P_pk"; "Peak torque T_pk"; "Base speed"; "Max speed"; ...
     "Constant-power speed ratio"; "Continuous power P_cont"; "Continuous torque T_cont"; ...
     "Gradeability power (motor shaft)"; "Top-speed power (motor shaft)"; ...
     "Peak wheel force / adhesion limit"; "Speed at max motor speed"; ...
     "UDDS points outside envelope"; "HWFET points outside envelope"; ...
     "UDDS max |T|"; "HWFET max |T|"; "UDDS max motor power"; "HWFET max motor power"; ...
     "UDDS rms torque"; "HWFET rms torque"], ...
    [t60; Ppk/1e3; Tpk; w_b*60/(2*pi); n_max; x_sel; Pcont/1e3; Tcont; P_grade/1e3; P_top/1e3; ...
     Tpk*P.G/P.r*P.eta_fd / F_adh; v_wmax*3.6; OP.UDDS.n_out; OP.HWFET.n_out; ...
     max(abs([OP.UDDS.T_max, OP.UDDS.T_min])); max(abs([OP.HWFET.T_max, OP.HWFET.T_min])); ...
     OP.UDDS.P_max/1e3; OP.HWFET.P_max/1e3; OP.UDDS.T_rms; OP.HWFET.T_rms], ...
    ["s"; "kW"; "N m"; "rpm"; "rpm"; "-"; "kW"; "N m"; "kW"; "kW"; "-"; "km/h"; ...
     "samples"; "samples"; "N m"; "N m"; "kW"; "kW"; "N m"; "N m"], ...
    'VariableNames', {'Quantity', 'Value', 'Unit'});
writetable(S, fullfile(resDir, 'motor_sizing_summary.csv'));
disp(S);
fprintf('Min P_pk for 0-60 = %.1f kW at x = %g (rounded to %.0f kW); adhesion-limited launch: %d\n', ...
    Ppk_min/1e3, x_sel, Ppk/1e3, adhLimited);
% rotating-mass sensitivity (delta = 1)
Pd = P; Pd.delta = 1;
fprintf('With delta = 1: min P_pk = %.1f kW, 0-60 with %.0f kW = %.2f s\n', ...
    min_power_for_t60(x_sel, w_max, Pd, k_aer, F_adh, v60)/1e3, Ppk/1e3, ...
    accel_time(Ppk, w_b, w_max, Pd, k_aer, F_adh, v60));

%% ---- Plots ----
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end

% (a) torque-speed envelope with operating points and requirement points
f = figure('Visible', 'off', 'Position', [100 100 900 600]); setLight(f); hold on; grid on; box on;
wg = linspace(1, w_max, 400); Te = min(Tpk, Ppk ./ wg); Tc = min(Tcont, Pcont ./ wg);
rpm = @(w) w * 60 / (2*pi);
plot(rpm(OP.UDDS.w),  OP.UDDS.T,  '.', 'Color', [0.30 0.55 0.85], 'MarkerSize', 4, 'DisplayName', 'UDDS points');
plot(rpm(OP.HWFET.w), OP.HWFET.T, '.', 'Color', [0.90 0.55 0.20], 'MarkerSize', 4, 'DisplayName', 'HWFET points');
plot(rpm(wg),  Te, 'k-',  'LineWidth', 2,   'DisplayName', sprintf('Peak envelope (%.0f kW, %.0f N m)', Ppk/1e3, Tpk));
plot(rpm(wg), -Te, 'k-',  'LineWidth', 2,   'HandleVisibility', 'off');
plot(rpm(wg),  Tc, 'k--', 'LineWidth', 1.2, 'DisplayName', sprintf('Continuous (%.0f kW, %.0f N m)', Pcont/1e3, Tcont));
plot(rpm(wg), -Tc, 'k--', 'LineWidth', 1.2, 'HandleVisibility', 'off');
wgp = w_of_v(v_g);  wtp = w_of_v(v_top);
plot(rpm(wgp), P_grade/wgp, 'rs', 'MarkerFaceColor', 'r', 'MarkerSize', 8, ...
    'DisplayName', sprintf('%g km/h on %g%s grade', P.v_grade_kmh, P.grade_deg, char(176)));
plot(rpm(wtp), P_top/wtp, 'r^', 'MarkerFaceColor', 'r', 'MarkerSize', 8, ...
    'DisplayName', sprintf('%g km/h flat', P.v_max_kmh));
xline(rpm(w_b), ':', 'Base speed', 'LabelVerticalAlignment', 'bottom', 'HandleVisibility', 'off');
yline(0, 'k:', 'HandleVisibility', 'off');
xlabel('Motor speed [rpm]'); ylabel('Motor torque [N m]');
title('Traction motor envelope and drive-cycle operating points');
legend('Location', 'northeast'); xlim([0 n_max]); ylim([-1.15 1.15] * Tpk);
exportgraphics(f, fullfile(resDir, 'motor_envelope.png'), 'Resolution', 150); close(f);

% (b) 0-60 run and required power vs x
f = figure('Visible', 'off', 'Position', [100 100 1000 380]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; plot(tt, vv / P.mph2ms, 'LineWidth', 1.6); grid on; hold on;
yline(60, 'k:'); xline(t60, 'r--', sprintf('%.2f s', t60), 'LabelVerticalAlignment', 'bottom');
xline(P.t0_60_max, 'k--', sprintf('target %g s', P.t0_60_max), 'LabelVerticalAlignment', 'middle');
xlabel('Time [s]'); ylabel('Speed [mph]'); title(sprintf('0-60 mph, P_{pk} = %.0f kW', Ppk/1e3));
xlim([0 max(P.t0_60_max, t60) + 1]);
nexttile; plot(x_list, Ppk_req / 1e3, 'o-', 'LineWidth', 1.4); grid on; hold on;
plot(x_sel, Ppk_min / 1e3, 'rs', 'MarkerFaceColor', 'r');
xlabel('Constant-power speed ratio x = \omega_{max}/\omega_b'); ylabel('Minimum P_{pk} [kW]');
title(sprintf('Peak power needed for 0-60 in %g s', P.t0_60_max));
exportgraphics(f, fullfile(resDir, 'motor_accel.png'), 'Resolution', 150); close(f);

%% ======================= local functions =======================
function setLight(f)
% Paper figures use the light theme regardless of the desktop setting.
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end

function Ppk = min_power_for_t60(x, w_max, P, k_aer, F_adh, v60)
% Bisection on P_pk so that the 0-60 time equals the target.
lo = 5e3; hi = 400e3;
for k = 1:40
    mid = (lo + hi) / 2;
    if accel_time(mid, w_max / x, w_max, P, k_aer, F_adh, v60) > P.t0_60_max, lo = mid; else, hi = mid; end
end
Ppk = hi;
end

function [t60, t, v, adhLimited] = accel_time(Ppk, w_b, w_max, P, k_aer, F_adh, v60)
% Full-throttle launch from rest on a flat road; returns the time to reach 60 mph.
Tpk = Ppk / w_b;
    function dv = rhs(~, v)
        w  = v * P.G / P.r;
        Tm = min(Tpk, Ppk / max(w, 1e-6)) * (w <= w_max);
        Fw = min(Tm * P.G / P.r * P.eta_fd, F_adh);
        dv = (Fw - P.Cr*P.m*P.g - k_aer*v^2) / (P.delta * P.m);
    end
    function [val, term, dir] = reach60(~, v), val = v - v60; term = 1; dir = 1; end
opts = odeset('Events', @reach60, 'RelTol', 1e-8, 'AbsTol', 1e-8, 'MaxStep', 0.05);
[t, v, te] = ode45(@rhs, [0 60], 0, opts);
if isempty(te), t60 = Inf; else, t60 = te(1); end
adhLimited = Tpk * P.G / P.r * P.eta_fd > F_adh;
end
