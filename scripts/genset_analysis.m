% Genset fuel use vs DC power and its best point.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
rpm = @(w) w * 30/pi;
GS = P.gs;  E = GS.engine;  ool = GS.ool;  b = GS.best;

% DC power to hold a constant speed
dc_at = @(v) local_dc_power(v, P);
P_dc_130 = dc_at(P.v_max_kmh / 3.6);
P_dc_100 = dc_at(100 / 3.6);
P_dc_90  = dc_at(90 / 3.6);

% Engine BSFC map with the optimal operating line
[Wm, Tm] = meshgrid(linspace(1000, 6600, 200) * pi/30, linspace(1, GS.k * max(E.ft_torque_Nm), 200));
Fm = GS.k * interp2(E.speed_radps, E.torque_Nm, E.fuel_gps, Wm, Tm / GS.k);
BS = Fm ./ (Wm .* Tm / 3.6e6);
Tav = GS.k * interp1(E.ft_speed_radps, E.ft_torque_Nm, Wm, 'linear', 0);
BS(Tm > Tav) = NaN;
f = figure('Visible', 'off', 'Position', [100 100 950 620]); setLight(f); hold on; box on;
lv = [200 225 230 235 240 245 250 260 270 285 300 330 370 450 600];
[C, h] = contourf(rpm(Wm), Tm, BS, lv, 'LineColor', [0.35 0.35 0.35], 'LineWidth', 0.4, 'HandleVisibility', 'off');
clabel(C, h, [230 240 250 270 300 370 450], 'FontSize', 8);
colormap(flipud(parula)); cb = colorbar; cb.Label.String = 'Engine BSFC [g/kWh]'; clim([220 450]);
wf = linspace(1000, 6600, 300) * pi/30;
plot(rpm(wf), GS.k * interp1(E.ft_speed_radps, E.ft_torque_Nm, wf), 'k-', 'LineWidth', 2, 'DisplayName', 'Maximum torque');
plot(rpm(ool.w), ool.T, 'r-', 'LineWidth', 2.2, 'DisplayName', 'Optimal operating line');
plot(rpm(b.w), b.T, 'kp', 'MarkerFaceColor', [1 0.45 0], 'MarkerSize', 16, 'DisplayName', ...
    sprintf('Best point: %.1f kW_{dc}, %.0f rpm, %.0f N m', b.P_dc/1e3, rpm(b.w), b.T));
for Pl = [10 20 30] * 1e3
    [~, i] = min(abs(ool.P_dc - Pl));
    plot(rpm(ool.w(i)), ool.T(i), 'wo', 'MarkerFaceColor', 'r', 'MarkerSize', 6, 'HandleVisibility', 'off');
    text(rpm(ool.w(i)) + 80, ool.T(i) - 3, sprintf('%.0f kW', Pl/1e3), 'Color', 'k', 'FontSize', 9, 'FontWeight', 'bold');
end
legend('Maximum torque', 'Optimal operating line', ['Best point: ' sprintf('%.1f kW_{dc}, %.0f rpm, %.0f N m', b.P_dc/1e3, rpm(b.w), b.T)], ...
    'Location', 'southeast');
xlabel('Engine (generator) speed [rpm]'); ylabel('Engine torque [N m]');
title(sprintf('Scaled L15B7 (k = %.3f, %.1f kW max, %.2f L equivalent) with the genset optimal operating line', ...
    GS.k, GS.P_eng_max/1e3, GS.disp_L));
xlim([1000 6600]); ylim([0 1.08 * GS.k * max(E.ft_torque_Nm)]);
exportgraphics(f, fullfile(resDir, 'genset_map.png'), 'Resolution', 150); close(f);

% Fuel rate and BSFC vs DC power
f = figure('Visible', 'off', 'Position', [100 100 1000 400]); setLight(f);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on; grid on; box on;
plot(ool.P_dc/1e3, ool.fuel, 'k-', 'LineWidth', 1.8);
plot(b.P_dc/1e3, b.fuel, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
plot([0 b.P_dc]/1e3, [0 b.fuel], 'k:', 'HandleVisibility', 'off');
xline(P_dc_130/1e3, 'b--', sprintf('130 km/h: %.1f kW', P_dc_130/1e3), 'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left');
xlabel('Genset DC power [kW]'); ylabel('Fuel rate [g/s]'); title('Fuel rate on the optimal operating line');
legend('Optimal operating line', 'Best point (tangent from origin)', 'Location', 'southeast');
nexttile; hold on; grid on; box on;
yyaxis left; plot(ool.P_dc/1e3, ool.bsfc_dc, '-', 'LineWidth', 1.8); ylabel('Fuel per DC energy [g/kWh_{dc}]'); ylim([200 500]);
plot(b.P_dc/1e3, b.bsfc_dc, 'p', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
yyaxis right; plot(ool.P_dc/1e3, 100 * ool.eta, '-', 'LineWidth', 1.4); ylabel('Genset efficiency, fuel \rightarrow DC [%]'); ylim([15 40]);
xline(P_dc_130/1e3, 'b--', 'HandleVisibility', 'off');
xlabel('Genset DC power [kW]');
title(sprintf('Best: %.0f g/kWh_{dc} (%.1f %%) at %.1f kW', b.bsfc_dc, 100 * b.eta, b.P_dc/1e3));
exportgraphics(f, fullfile(resDir, 'genset_ool.png'), 'Resolution', 150); close(f);

% Summary
eng_bsfc_best = min(BS(:), [], 'omitnan');
[~, i130] = min(abs(ool.P_dc - P_dc_130));
rows = { ...
    'Genset rated DC power', GS.P_dc_rated/1e3, 'kW';
    'Engine scale factor k (torque and fuel)', GS.k, '-';
    'Scaled engine max power', GS.P_eng_max/1e3, 'kW';
    'Equivalent displacement', GS.disp_L, 'L';
    'Generator peak torque / base speed', GS.gen.T_pk, 'N m';
    'Engine minimum BSFC (map)', eng_bsfc_best, 'g/kWh';
    'Best genset point DC power', b.P_dc/1e3, 'kW';
    'Best genset point speed', rpm(b.w), 'rpm';
    'Best genset point torque', b.T, 'N m';
    'Best genset point fuel rate', b.fuel, 'g/s';
    'Best genset point fuel per DC energy', b.bsfc_dc, 'g/kWh_dc';
    'Best genset point efficiency (fuel -> DC)', 100 * b.eta, '%';
    'DC power to hold 90 km/h', P_dc_90/1e3, 'kW';
    'DC power to hold 100 km/h', P_dc_100/1e3, 'kW';
    'DC power to hold 130 km/h (minimum rating)', P_dc_130/1e3, 'kW';
    'Rating margin over 130 km/h', 100 * (GS.P_dc_rated / P_dc_130 - 1), '%';
    'Genset efficiency at 130 km/h power', 100 * ool.eta(i130), '%'};
T = cell2table(rows, 'VariableNames', {'Quantity', 'Value', 'Unit'});
writetable(T, fullfile(resDir, 'genset_summary.csv'));  disp(T);
save(fullfile(resDir, 'genset_ool.mat'), '-struct', 'ool');

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end

function P_dc = local_dc_power(v, P)
% DC bus power to hold a steady speed.
F = P.Cr*P.m*P.g + 0.5*P.rho*P.Cd*P.A*v^2;
w = v * P.G / P.r;  T = F * P.r / P.G / P.eta_fd;
Pe = machine_power(T, w, P.mot);
P_dc = inverter_dc(Pe, interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5), P.inv, T / P.mot.kt);
end
