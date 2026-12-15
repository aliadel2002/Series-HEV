function paper_figures()
% Figures for the paper.

root = fileparts(fileparts(mfilename('fullpath')));
res  = fullfile(root, 'results');
out  = fullfile(root, 'paper', 'figs');
if ~exist(out, 'dir'), mkdir(out); end
addpath(root, fullfile(root, 'scripts'));
evalin('base', sprintf('run(''%s'');', fullfile(root, 'init_params.m')));
P = evalin('base', 'P');

try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
set(groot, 'defaultAxesFontSize', 8, 'defaultTextFontSize', 8, 'defaultLegendFontSize', 7, ...
    'defaultAxesFontName', 'Helvetica', 'defaultTextFontName', 'Helvetica', ...
    'defaultLineLineWidth', 1.0, 'defaultAxesLineWidth', 0.6, 'defaultAxesTitleFontWeight', 'normal', ...
    'defaultAxesTitleFontSizeMultiplier', 1, 'defaultAxesLabelFontSizeMultiplier', 1);
C.th = [0.80 0.15 0.10];  C.lf = [0.10 0.35 0.80];  C.g = [0.85 0.85 0.85];
COL = 3.5;  DBL = 7.16;

% Traction motor efficiency map with the envelope and the cycle points
M = P.mot;
nv = linspace(1, 9500, 300);  wv = nv * pi / 30;
Tv = linspace(-M.T_pk, M.T_pk, 301)';
[W2, T2] = meshgrid(wv, Tv);
[Pe, ~, Tl] = machine_power(T2, W2, M);
eta = T2 .* W2 ./ Pe;  g = T2 < 0;  eta(g) = Pe(g) ./ (T2(g) .* W2(g));
eta(abs(T2) > Tl | abs(T2) < 2) = NaN;
f = fig(COL, 2.75);  ax = axes(f);  hold(ax, 'on');  box(ax, 'on');
contourf(ax, nv, Tv, 100 * eta, [70 80 85 88 90 92 94 95 96 97 97.5], 'LineColor', [0.4 0.4 0.4], 'LineWidth', 0.3);
[c, h] = contour(ax, nv, Tv, 100 * eta, [80 88 92 94 96 97], 'LineColor', [0.25 0.25 0.25], 'LineWidth', 0.3);
clabel(c, h, 'FontSize', 6, 'LabelSpacing', 450);
colormap(ax, parula);  clim(ax, [70 98]);
cb = colorbar(ax);  cb.Label.String = 'Efficiency [%]';  cb.FontSize = 7;
Tp = min(M.T_pk, M.P_pk ./ wv);  Tc = min(M.T_cont, M.P_cont ./ wv);
plot(ax, nv, Tp, 'k-', nv, -Tp, 'k-', 'LineWidth', 1.3);
plot(ax, nv, Tc, 'k--', nv, -Tc, 'k--', 'LineWidth', 0.8);
for cy = {'UDDS', 'HWFET'}
    R = load(fullfile(res, ['ctl_th_' cy{1} '.mat']));
    k = 1:5:numel(R.t);  mk = R.w_mot(k) > 0;
    if strcmp(cy{1}, 'UDDS'), mc = [0.85 0.1 0.1]; else, mc = [1 1 1]; end
    plot(ax, R.w_mot(k(mk)) * 30 / pi, R.T_mot(k(mk)), '.', 'Color', mc, 'MarkerSize', 3);
end
[Tg, wg] = steady_point(P, 100 / 3.6, P.grade_deg);  [Tt, wt] = steady_point(P, 130 / 3.6, 0);
plot(ax, wg * 30 / pi, Tg, 'ks', 'MarkerFaceColor', [1 0.85 0], 'MarkerSize', 5);
text(ax, wg * 30 / pi - 150, Tg + 30, '5\circ, 100 km/h', 'FontSize', 7, 'HorizontalAlignment', 'right', 'BackgroundColor', 'w', 'Margin', 0.5);
plot(ax, wt * 30 / pi, Tt, 'kd', 'MarkerFaceColor', [1 0.85 0], 'MarkerSize', 5);
text(ax, wt * 30 / pi + 100, Tt - 45, '130 km/h', 'FontSize', 7, 'HorizontalAlignment', 'right', 'BackgroundColor', 'w', 'Margin', 0.5);
xlim(ax, [0 9500]);  ylim(ax, [-1.05 1.05] * M.T_pk);
xlabel(ax, 'Motor speed [rpm]');  ylabel(ax, 'Motor torque [N\cdotm]');
text(ax, 6800, 250, 'motoring', 'FontSize', 7);  text(ax, 6800, -250, 'generating', 'FontSize', 7);
save_fig(f, out, 'motor_map');

% Component models: inverter, generator, battery
f = fig(DBL, 4.3);  tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
Vi = readtable(fullfile(res, 'val_inverter.csv'));
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
plot(ax, Vi.P_ac_W / 1e3, Vi.loss_sim_W / 1e3, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 4, 'DisplayName', 'Simscape IGBT bridge (conduction)');
plot(ax, Vi.P_ac_W / 1e3, Vi.loss_map_W / 1e3, 's-', 'Color', C.th, 'MarkerSize', 4, 'DisplayName', 'model, (6/\pi)V_{on}I_{pk}+1.5R_{on}I_{pk}^2');
plot(ax, Vi.P_ac_W / 1e3, Vi.loss_L29_W / 1e3, '^--', 'Color', [0.5 0.5 0.5], 'MarkerSize', 4, 'DisplayName', '2V_{on}I_{dc} (two devices on I_{dc})');
plot(ax, Vi.P_ac_W / 1e3, Vi.loss_map_with_switching_W / 1e3, 'd-', 'Color', C.lf, 'MarkerSize', 4, 'DisplayName', 'model incl. switching (10 kHz)');
xlabel(ax, 'AC output power [kW]');  ylabel(ax, 'Inverter loss [kW]');  ylim(ax, [0 3.6]);
legend(ax, 'Location', 'northwest', 'FontSize', 6.5);  title(ax, '(a) Inverter loss curve and Simscape check');
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
V_bus = interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5);
ns = [1500 3000 5000 7000 9000];  cm = lines(numel(ns));
for i = 1:numel(ns)
    w = ns(i) * pi / 30;  T = linspace(5, min(M.T_pk, M.P_pk / w), 120);
    Pac = machine_power(T, w * ones(size(T)), M);
    Pdc = inverter_dc(Pac, V_bus, P.inv, T / M.kt);
    plot(ax, T, 100 * Pac ./ Pdc, '-', 'Color', cm(i, :), 'DisplayName', sprintf('%d rpm', ns(i)));
end
[~, ~, Lr] = inverter_dc(machine_power(M.T_pk, M.w_b, M), V_bus, P.inv, M.T_pk / M.kt);
plot(ax, M.T_pk, 100 * machine_power(M.T_pk, M.w_b, M) / (machine_power(M.T_pk, M.w_b, M) + Lr), 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 7, 'HandleVisibility', 'off');
text(ax, M.T_pk + 3, 97.45, sprintf('rated corner: %.2f kW loss', Lr / 1e3), 'HorizontalAlignment', 'right', 'FontSize', 7);
ylim(ax, [94 98.5]);  xlim(ax, [0 350]);
xlabel(ax, 'Motor torque [N\cdotm]');  ylabel(ax, 'Inverter efficiency [%]');
legend(ax, 'Location', 'southwest', 'NumColumns', 2, 'FontSize', 6.5);  title(ax, '(b) Inverter efficiency vs load (342 V bus)');
Gm = P.gs.gen;  ng = linspace(1000, 6600, 200);  wgv = ng * pi / 30;
Tgv = linspace(1, Gm.T_pk, 200)';  [Wg, Tgm] = meshgrid(wgv, Tgv);
[Pg_e, ~, Tlg] = machine_power(-Tgm, Wg, Gm);
eg = -Pg_e ./ (Tgm .* Wg);  eg(Tgm > Tlg | eg <= 0) = NaN;
ax = nexttile(tl);  hold(ax, 'on');  box(ax, 'on');
contourf(ax, ng, Tgv, 100 * eg, [80 85 88 90 92 94 95 96 97 97.5 98], 'LineColor', [0.4 0.4 0.4], 'LineWidth', 0.3);
[c, h] = contour(ax, ng, Tgv, 100 * eg, [90 94 96 97], 'LineColor', [0.25 0.25 0.25], 'LineWidth', 0.3);
clabel(c, h, 'FontSize', 6, 'LabelSpacing', 250);  colormap(ax, parula);  clim(ax, [80 98.5]);
cb = colorbar(ax);  cb.Label.String = 'Generator efficiency [%]';  cb.FontSize = 7;
plot(ax, ng, min(Gm.T_pk, Gm.P_pk ./ wgv), 'k-', 'LineWidth', 1.2);
ool = P.gs.ool;  plot(ax, ool.w * 30 / pi, ool.T, 'w-', 'LineWidth', 1.4);
plot(ax, P.gs.best.w * 30 / pi, P.gs.best.T, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 8);
text(ax, P.gs.best.w * 30 / pi - 120, P.gs.best.T + 14, 'genset best point', 'FontSize', 7, 'HorizontalAlignment', 'right', 'BackgroundColor', 'w', 'Margin', 0.5);
text(ax, 3400, 102, 'optimal operating line', 'FontSize', 7, 'BackgroundColor', 'w', 'Margin', 0.5);
xlabel(ax, 'Generator speed [rpm]');  ylabel(ax, 'Shaft torque [N\cdotm]');
title(ax, sprintf('(c) Generator efficiency (%.0f kW, %.1f%% at rated)', Gm.P_pk / 1e3, 97.6));
B = P.bat;  s = linspace(0, 1, 101);  Voc = interp1(B.SOC_bp, B.OCV_tb, s);
Pd = min((Voc - B.R_dis * B.I_max_dis) * B.I_max_dis, Voc.^2 / (4 * B.R_dis));
Pc = (Voc + B.R_ch * B.I_max_ch) * B.I_max_ch;
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
patch(ax, 100 * [B.SOC_min B.SOC_max B.SOC_max B.SOC_min], [250 250 450 450], [0.9 0.95 0.9], 'EdgeColor', 'none', 'HandleVisibility', 'off');
yyaxis(ax, 'left');  plot(ax, 100 * s, Voc, 'k-', 'LineWidth', 1.3, 'DisplayName', 'OCV');
plot(ax, 100 * B.SOC_bp, B.OCV_tb, 'ko', 'MarkerSize', 3, 'HandleVisibility', 'off');
ylabel(ax, 'Open-circuit voltage [V]');  ylim(ax, [280 450]);  ax.YColor = 'k';
yyaxis(ax, 'right');  plot(ax, 100 * s, Pd / 1e3, '-', 'Color', C.th, 'DisplayName', 'max discharge power');
plot(ax, 100 * s, Pc / 1e3, '--', 'Color', C.lf, 'DisplayName', 'max charge power');
ylabel(ax, 'Terminal power limit [kW]');  ylim(ax, [40 90]);  ax.YColor = 'k';
text(ax, 60, 44, 'allowed SOC window', 'HorizontalAlignment', 'center', 'FontSize', 7, 'Color', [0.2 0.45 0.2]);
xlabel(ax, 'State of charge [%]');  legend(ax, 'Location', 'northwest', 'FontSize', 6.5);
title(ax, sprintf('(d) Battery %s, %.2f kWh: OCV and limits', B.layout, B.E_kWh));
save_fig(f, out, 'components');

% Genset fuel and efficiency vs DC power
o = P.gs.ool;  ok = isfinite(o.fuel);
f = fig(COL, 2.35);  ax = axes(f);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
yyaxis(ax, 'left');  plot(ax, o.P_dc(ok) / 1e3, o.fuel(ok), 'k-', 'LineWidth', 1.3);
ylabel(ax, 'Fuel rate on the OOL [g/s]');  ax.YColor = 'k';
yyaxis(ax, 'right');  plot(ax, o.P_dc(ok) / 1e3, 100 * o.eta(ok), '-', 'Color', C.th, 'LineWidth', 1.3);
plot(ax, P.gs.best.P_dc / 1e3, 100 * P.gs.best.eta, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 8);
ylabel(ax, 'Fuel-to-DC efficiency [%]');  ax.YColor = C.th;  ylim(ax, [0 40]);
text(ax, 17.5, 25.5, sprintf('best: %.1f kW\n%.0f g/kWh_{dc}, %.1f%%', ...
    P.gs.best.P_dc / 1e3, P.gs.best.bsfc_dc, 100 * P.gs.best.eta), 'HorizontalAlignment', 'center', 'FontSize', 6.8, ...
    'BackgroundColor', 'w', 'Margin', 0.5);
xline(ax, 30.55, ':', '130 km/h', 'FontSize', 7, 'LabelVerticalAlignment', 'bottom');
xline(ax, 54.9, ':', '5\circ grade', 'FontSize', 7, 'LabelVerticalAlignment', 'bottom');
xlabel(ax, 'Genset DC output power [kW]');  xlim(ax, [0 61]);
save_fig(f, out, 'genset');

% Controllers: speed, genset power and SOC, both cycles
f = fig(DBL, 3.9);  tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cyc = {'UDDS', 'HWFET'};  Rc = struct();
for i = 1:2
    Rc.th.(cyc{i}) = load(fullfile(res, ['ctl_th_' cyc{i} '.mat']));
    Rc.lf.(cyc{i}) = load(fullfile(res, ['ctl_lf_' cyc{i} '.mat']));
end
for i = 1:2
    a = Rc.th.(cyc{i});  b = Rc.lf.(cyc{i});
    ax = nexttile(tl, i);  plot(ax, a.t, a.v * 3.6, 'k-', 'LineWidth', 0.8);  grid(ax, 'on');
    ylabel(ax, 'Speed [km/h]');  xlim(ax, [0 a.t(end)]);
    title(ax, cyc{i});
    ax = nexttile(tl, i + 2);  hold(ax, 'on');  grid(ax, 'on');
    plot(ax, a.t, a.P_gs / 1e3, '-', 'Color', C.th, 'DisplayName', 'thermostatic');
    plot(ax, b.t, b.P_gs / 1e3, '-', 'Color', C.lf, 'DisplayName', 'load-following');
    ylabel(ax, 'Genset DC [kW]');  xlim(ax, [0 a.t(end)]);  ylim(ax, [0 34]);
    if i == 1, legend(ax, 'Location', 'north', 'Orientation', 'horizontal', 'FontSize', 6.5); end
    ax = nexttile(tl, i + 4);  hold(ax, 'on');  grid(ax, 'on');
    plot(ax, a.t, 100 * a.SOC, '-', 'Color', C.th);  plot(ax, b.t, 100 * b.SOC, '-', 'Color', C.lf);
    yline(ax, [55 65], ':', 'Color', C.th, 'LineWidth', 0.6);
    ylabel(ax, 'SOC [%]');  xlabel(ax, 'Time [s]');  xlim(ax, [0 a.t(end)]);  ylim(ax, [53 67]);
end
save_fig(f, out, 'controllers');

% Engine operating points on the BSFC map
Gd = P.gs.grid;  bs = Gd.fuel ./ (Gd.T .* Gd.w) * 3.6e6;
f = fig(COL, 2.6);  ax = axes(f);  hold(ax, 'on');  box(ax, 'on');
nG = Gd.w * 30 / pi;
[c, h] = contour(ax, nG, Gd.T, bs, [225 230 240 250 260 280 300 350 450], 'LineColor', [0.55 0.55 0.55], 'LineWidth', 0.5, 'HandleVisibility', 'off');
clabel(c, h, 'FontSize', 6, 'LabelSpacing', 340, 'Color', [0.35 0.35 0.35]);
plot(ax, Gd.w_vec * 30 / pi, Gd.T_avail, 'k-', 'LineWidth', 1.2, 'DisplayName', 'max torque');
plot(ax, o.w(ok) * 30 / pi, o.T(ok), 'k--', 'LineWidth', 0.9, 'DisplayName', 'optimal operating line');
mk = {'.', 's'};  ms = [5 5];  mcol = {C.lf, [0.3 0.8 0.95]};
for i = [2 1]
    b = Rc.lf.(cyc{i});  on = b.on;
    plot(ax, b.w_eng(on) * 30 / pi, b.T_eng(on), mk{i}, 'Color', mcol{i}, 'MarkerSize', ms(i), ...
        'DisplayName', sprintf('load-following, %s', cyc{i}));
end
a = Rc.th.UDDS;  on = find(a.on, 1);
plot(ax, a.w_eng(on) * 30 / pi, a.T_eng(on), 'p', 'Color', 'k', 'MarkerFaceColor', C.th, 'MarkerSize', 9, ...
    'DisplayName', 'thermostatic, both cycles');
xlabel(ax, 'Engine speed [rpm]');  ylabel(ax, 'Engine torque [N\cdotm]');
xlim(ax, [1000 6600]);  ylim(ax, [0 1.05 * max(Gd.T_avail)]);
legend(ax, 'Location', 'southeast', 'FontSize', 6.2);
save_fig(f, out, 'operating_points');

% Baseline energy flow
Bs = readtable(fullfile(res, 'baseline_summary.csv'));
f = fig(COL, 2.75);  tl = tiledlayout(f, 1, 1, 'Padding', 'compact');  ax = nexttile(tl);  hold(ax, 'on');  box(ax, 'on');  grid(ax, 'on');
cats_in  = {'fuel', 'braking at wheels', 'drawn from battery'};
cats_out = {'genset loss', 'battery loss', 'stored in battery', 'inverter loss', 'motor loss', 'final drive loss', 'wheel traction'};
Y = zeros(4, 10);  lab = {};
for i = 1:2
    r = Bs(strcmp(Bs.controller, 'Thermostatic') & strcmp(Bs.cycle, cyc{i}), :);
    Y(2*i-1, 1:3) = [r.E_fuel_kWh, r.E_wheel_braking_kWh, max(-r.E_battery_stored_kWh, 0)];
    Y(2*i,   4:10) = [r.E_genset_loss_kWh, r.E_battery_loss_kWh, max(r.E_battery_stored_kWh, 0), r.E_inverter_loss_kWh, ...
                      r.E_motor_loss_kWh, r.E_final_drive_loss_kWh, r.E_wheel_traction_kWh];
    lab = [lab, {sprintf('%s in', cyc{i}), sprintf('%s out', cyc{i})}];
end
pos = [1 2 3.6 4.6];
hb = barh(ax, pos, Y, 'stacked', 'BarWidth', 0.8);
cm = [0.35 0.35 0.35; 0.55 0.75 0.95; 0.92 0.76 0.32; 0.80 0.30 0.20; 0.60 0.45 0.75; 0.75 0.65 0.90; 0.30 0.55 0.85; 0.20 0.70 0.75; 0.55 0.55 0.55; 0.30 0.65 0.35];
nm = [cats_in, cats_out];
for j = 1:10, hb(j).FaceColor = cm(j, :); hb(j).EdgeColor = 'none'; hb(j).DisplayName = nm{j}; end
for i = 1:4
    x0 = 0;
    for j = 1:10
        if Y(i, j) > 0.45, text(ax, x0 + Y(i, j) / 2, pos(i), sprintf('%.2f', Y(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 6.5, 'Color', 'w'); end
        x0 = x0 + Y(i, j);
    end
end
set(ax, 'YTick', pos, 'YTickLabel', lab, 'YDir', 'reverse');
xlabel(ax, 'Energy per cycle [kWh]');  xlim(ax, [0 7.4]);
lg = legend(hb(1:10), 'NumColumns', 3, 'FontSize', 5.8);  lg.Layout.Tile = 'south';  lg.ItemTokenSize = [8 6];
save_fig(f, out, 'energy_flow');

% Design space: MPG vs one variable, infeasible spans shaded
SW = load(fullfile(res, 'sweep_results.mat'));  T = SW.T;  nom = SW.nom;  gv = SW.gv;
vars = {'P_mot_kW', 'P_gs_kW', 'E_bat_kWh', 'G'};  key = {'Pm', 'Pg', 'Eb', 'G'};
xl = {'Motor peak power [kW]', 'Genset DC rating [kW]', 'Battery energy [kWh]', 'Final-drive ratio G'};
f = fig(DBL, 2.1);  tl = tiledlayout(f, 1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
for kv = 1:4
    sel = true(height(T), 1);
    for j = 1:4
        if j ~= kv, sel = sel & abs(T.(vars{j}) - nom.(key{j})) < 1e-6; end
    end
    st = sortrows(T(sel, :), vars{kv});  x = st.(vars{kv});
    ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
    yl = [52 68];
    bad = ~(st.ok_accel & st.ok_top & st.ok_grade);  dx = min(diff(x)) / 2;
    for j = find(bad)'
        xa = x(j) - dx;  xb = x(j) + dx;
        if j > 1, xa = (x(j - 1) + x(j)) / 2; end
        if j < numel(x), xb = (x(j) + x(j + 1)) / 2; end
        patch(ax, [xa xb xb xa], yl([1 1 2 2]), C.g, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    end
    for s = {'th', 'lf'}
        y = st.([s{1} '_mpg_comb']);  okf = logical(st.([s{1} '_feasible']));
        plot(ax, x, y, '-', 'Color', C.(s{1}), 'HandleVisibility', 'off');
        plot(ax, x(okf), y(okf), 'o', 'Color', C.(s{1}), 'MarkerFaceColor', C.(s{1}), 'MarkerSize', 3.5, 'HandleVisibility', 'off');
        plot(ax, x(~okf), y(~okf), 'o', 'Color', C.(s{1}), 'MarkerFaceColor', 'w', 'MarkerSize', 3.5, 'HandleVisibility', 'off');
    end
    xline(ax, nom.(key{kv}), 'k:', 'HandleVisibility', 'off');
    ylim(ax, yl);  xlim(ax, [x(1) - dx, x(end) + dx]);  xlabel(ax, xl{kv});
    if kv == 1, ylabel(ax, 'Combined mpg (SOC-corr.)'); end
    if kv == 3
        plot(ax, nan, nan, '-o', 'Color', C.th, 'MarkerFaceColor', C.th, 'MarkerSize', 3.5, 'DisplayName', 'thermostatic');
        plot(ax, nan, nan, '-o', 'Color', C.lf, 'MarkerFaceColor', C.lf, 'MarkerSize', 3.5, 'DisplayName', 'load-following');
        plot(ax, nan, nan, 'ko', 'MarkerFaceColor', 'w', 'MarkerSize', 3.5, 'DisplayName', 'infeasible');
        patch(ax, nan, nan, C.g, 'EdgeColor', 'none', 'DisplayName', 'fails a target');
        legend(ax, 'Location', 'southeast', 'FontSize', 6);
    end
end
save_fig(f, out, 'sweep_1d');

% Design space: best feasible MPG over the other two variables
f = fig(DBL, 2.45);  tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
pairs = {{'P_mot_kW', 'P_gs_kW', 'Pm', 'Pg'}, {'E_bat_kWh', 'G', 'Eb', 'G'}};
ttl = {'(a) motor power \times genset rating', '(b) battery energy \times final-drive ratio'};
Rq = load(fullfile(res, 'rec_results.mat'));  Ro = load(fullfile(res, 'opt_results.mat'));
for p = 1:2
    xv = gv.(pairs{p}{3});  yv = gv.(pairs{p}{4});
    Z = nan(numel(yv), numel(xv));  Fs = false(size(Z));
    for i = 1:numel(xv)
        for j = 1:numel(yv)
            sel = abs(T.(pairs{p}{1}) - xv(i)) < 1e-6 & abs(T.(pairs{p}{2}) - yv(j)) < 1e-6 & T.th_feasible == 1;
            if any(sel), Z(j, i) = max(T.th_mpg_comb(sel)); Fs(j, i) = true; end
        end
    end
    ax = nexttile(tl);  hold(ax, 'on');  box(ax, 'on');
    im = imagesc(ax, 1:numel(xv), 1:numel(yv), Z);  set(im, 'AlphaData', Fs);  ax.Color = C.g;
    colormap(ax, parula);  clim(ax, [60 64.5]);
    set(ax, 'XTick', 1:numel(xv), 'XTickLabel', compose('%g', round(xv, 2)), 'YTick', 1:numel(yv), ...
        'YTickLabel', compose('%g', yv), 'YDir', 'normal');
    xlim(ax, [0.5 numel(xv) + 0.5]);  ylim(ax, [0.5 numel(yv) + 0.5]);
    xr = Rq.x_rec;  xo = Ro.R(3).x;
    vals = {[nom.(pairs{p}{3}), nom.(pairs{p}{4})], ...
            pick(p, [xr(1) xr(2) make_battery([], 'power', xr(3)).E_kWh xr(4)]), ...
            pick(p, [xo(1) xo(2) make_battery([], 'power', round(xo(3))).E_kWh xo(4)])};
    mks = {'kp', 'ko', 'kd'};  mfc = {'w', [1 0.85 0], [0.90 0.22 0.15]};  msz = [6.5, 5.2, 4.8];  nms = {'nominal', 'recommended', 'ga optimum'};
    mx = zeros(1, 3);  my = zeros(1, 3);
    for m = 1:3
        mx(m) = interp1(xv, 1:numel(xv), vals{m}(1), 'linear', 'extrap');  my(m) = interp1(yv, 1:numel(yv), vals{m}(2), 'linear', 'extrap');
        plot(ax, mx(m), my(m), mks{m}, 'MarkerFaceColor', mfc{m}, 'MarkerSize', msz(m), 'LineWidth', 0.9, 'DisplayName', nms{m});
    end
    for i = 1:numel(xv)
        for j = 1:numel(yv)
            if ~Fs(j, i), continue; end
            hit = any(abs(mx - i) < 0.5 & abs(my - (j + 0.3)) < 0.4);
            t = text(ax, i, j + 0.3, sprintf('%.1f', Z(j, i)), 'HorizontalAlignment', 'center', 'FontSize', 5.5, 'Color', 'k');
            if hit, set(t, 'BackgroundColor', 'w', 'Margin', 0.3); end
        end
    end
    xlabel(ax, xl{strcmp(vars, pairs{p}{1})});  ylabel(ax, xl{strcmp(vars, pairs{p}{2})});  title(ax, ttl{p});
    if p == 2, legend(ax, 'Location', 'northeastoutside', 'FontSize', 6.5); end
end
cb = colorbar(ax);  cb.Layout.Tile = 'east';  cb.Label.String = 'Best feasible combined mpg';
save_fig(f, out, 'sweep_maps');

% Optimization convergence
f = fig(COL, 2.3);  ax = axes(f);  hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
cols = {C.th, C.lf, [0.95 0.55 0.05], [0.45 0.25 0.65], [0.2 0.6 0.35]};
nms = {'surrogateopt, thermostatic', 'surrogateopt, load-following', 'ga, thermostatic', ...
       'surrogateopt, th., mass model 46 Wh/kg', 'surrogateopt, th., mass model 75 Wh/kg'};
sty = {'-', '-', '-', '--', '--'};
for k = 1:numel(Ro.R)
    h = Ro.R(k).hist;  okh = isfinite(h(:, 2));
    stairs(ax, h(okh, 1), 100 ./ h(okh, 2), sty{k}, 'Color', cols{k}, 'LineWidth', 1.1, 'DisplayName', nms{k});
end
sb = SW.Sm(strcmp(SW.Sm.design, 'best feasible'), :);
yline(ax, sb.mpg_comb_corr(1), ':', 'Color', C.th, 'LineWidth', 1, 'DisplayName', 'grid best, thermostatic (2430 designs)');
yline(ax, sb.mpg_comb_corr(2), ':', 'Color', C.lf, 'LineWidth', 1, 'DisplayName', 'grid best, load-following');
xlabel(ax, 'Function evaluations');  ylabel(ax, 'Best feasible combined mpg');  ylim(ax, [56.5 65]);  xlim(ax, [0 1500]);
legend(ax, 'Location', 'southeast', 'FontSize', 5.8);
save_fig(f, out, 'convergence');

% Recommended design: where the fuel energy goes, and the highway penalty
f = fig(DBL, 2.2);  tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(tl);  hold(ax, 'on');  box(ax, 'on');  grid(ax, 'on');
Y = [Rq.L.UDDS; Rq.L.HWFET];  posb = [1 2 3.4 4.4];
hb = barh(ax, posb, Y, 'stacked', 'BarWidth', 0.8);
cm = [0.80 0.30 0.20; 0.95 0.60 0.25; 0.60 0.45 0.75; 0.30 0.55 0.85; 0.20 0.70 0.75; 0.55 0.55 0.55; 0.30 0.65 0.35];
for j = 1:numel(hb), hb(j).FaceColor = cm(j, :); hb(j).EdgeColor = 'none'; hb(j).DisplayName = Rq.cats{j}; end
for i = 1:4
    x0 = 0;
    for j = 1:size(Y, 2)
        if Y(i, j) > 0.45, text(ax, x0 + Y(i, j) / 2, posb(i), sprintf('%.2f', Y(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 6.5, 'Color', 'w'); end
        x0 = x0 + Y(i, j);
    end
end
set(ax, 'YTick', posb, 'YTickLabel', {'UDDS nominal', 'UDDS recommended', 'HWFET nominal', 'HWFET recommended'}, 'YDir', 'reverse');
xlabel(ax, 'SOC-corrected fuel energy per cycle [kWh]');  xlim(ax, [0 6.5]);
lg = legend(ax, 'Location', 'southoutside', 'NumColumns', 4, 'FontSize', 6);  lg.ItemTokenSize = [8 6];  title(ax, '(a) Where the fuel energy goes (SOC-corrected)');
ax = nexttile(tl);  hold(ax, 'on');  box(ax, 'on');  grid(ax, 'on');
Th = Rq.Th;  Mg = [Th.mpg_series_corr, Th.mpg_direct_drive_ideal];
hb = bar(ax, 1:2, Mg, 'grouped', 'BarWidth', 0.75);
hb(1).FaceColor = C.th;  hb(2).FaceColor = [0.55 0.55 0.55];
hb(1).DisplayName = 'series HEV (recommended)';  hb(2).DisplayName = 'same engine, ideal direct drive';
for i = 1:2
    for j = 1:2
        text(ax, hb(j).XEndPoints(i), Mg(i, j) - 6.5, sprintf('%.1f', Mg(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 7, 'Color', 'w', 'FontWeight', 'bold');
    end
    text(ax, i, max(Mg(i, :)) + 4.5, sprintf('series %+.1f%% fuel', Th.series_fuel_penalty_pct(i)), 'HorizontalAlignment', 'center', 'FontSize', 7, 'FontWeight', 'bold');
end
set(ax, 'XTick', 1:2, 'XTickLabel', {'UDDS', 'HWFET'});  xlim(ax, [0.4 2.6]);
ylabel(ax, 'Fuel economy [mpg]');  ylim(ax, [0 125]);  lg = legend(ax, 'Location', 'north', 'FontSize', 6.3);  lg.ItemTokenSize = [8 6];
title(ax, '(b) Series HEV vs ideal direct drive');
save_fig(f, out, 'recommendation');

fprintf('paper_figures: written to %s\n', out);
end

function f = fig(w, h)
f = figure('Visible', 'off', 'Units', 'inches', 'Position', [1 1 w h], 'Color', 'w');
try, theme(f, 'light'); catch, end
end

function save_fig(f, out, name)
% Save a figure as PDF and PNG.
exportgraphics(f, fullfile(out, ['fig_' name '.pdf']), 'ContentType', 'vector');
exportgraphics(f, fullfile(out, ['fig_' name '.png']), 'Resolution', 300);
close(f);
end

function [T, w] = steady_point(P, v, grade_deg)
% Motor torque and speed at a steady speed and grade.
a = deg2rad(grade_deg);
F = P.Cr * P.m * P.g * cos(a) + P.m * P.g * sin(a) + 0.5 * P.rho * P.Cd * P.A * v^2;
w = v * P.G / P.r;  T = F * P.r / P.G / P.eta_fd;
end

function v = pick(p, x)
% The two design variables shown in map p.
if p == 1, v = x([1 2]); else, v = x([3 4]); end
end
