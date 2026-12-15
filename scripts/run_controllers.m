% Thermostatic vs load-following control on both cycles.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
rpm = @(w) w * 30/pi;
cycles = {'UDDS', 'HWFET'};  ctls = {'th', 'lf'};
names  = struct('th', 'Thermostatic', 'lf', 'Load-following');
colors = struct('th', [0.85 0.2 0.1], 'lf', [0.1 0.35 0.85]);
Rs = struct();  rows = {};
for c = 1:2
    W = load(fullfile(resDir, sprintf('wheel_demand_%s.mat', cycles{c})));
    for s = 1:2
        R = simulate_series(W, P, P.ctl.(ctls{s}));
        Rs.(cycles{c}).(ctls{s}) = R;
        save(fullfile(resDir, sprintf('ctl_%s_%s.mat', ctls{s}, cycles{c})), '-struct', 'R');
        on_pts = R.on;
        rows(end+1, :) = {cycles{c}, names.(ctls{s}), R.fuel_g, R.mpg, 100 * R.dSOC, R.fuel_corr_g, R.mpg_corr, ...
            R.n_starts, R.t_on_s, R.Ah_throughput, R.kWh_throughput, 100 * R.SOC_min, 100 * R.SOC_max, ...
            mean(R.P_gs(on_pts)) / 1e3, sum(R.fuel_gps) / max(sum(R.P_gs) * R.dt / 3.6e6, eps) * R.dt, ...
            R.E.bat_loss, R.short_power_s};
    end
end
T = cell2table(rows, 'VariableNames', {'cycle', 'controller', 'fuel_g', 'mpg', 'dSOC_pct', 'fuel_corr_g', ...
    'mpg_corr', 'engine_starts', 'engine_on_s', 'battery_Ah', 'battery_kWh', 'SOC_min_pct', 'SOC_max_pct', ...
    'mean_genset_kW_when_on', 'genset_g_per_kWh_dc', 'battery_loss_kWh', 'unmet_demand_s'});
writetable(T, fullfile(resDir, 'ctl_summary.csv'));  disp(T);

% SOC and genset power, both controllers, per cycle
for c = 1:2
    f = figure('Visible', 'off', 'Position', [100 100 1000 720]); setLight(f);
    tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact');
    Rt = Rs.(cycles{c}).th;
    nexttile; plot(Rt.t, Rt.v * 3.6, 'k', 'LineWidth', 1); grid on; ylabel('Speed [km/h]');
    title(sprintf('%s: thermostatic %.1f mpg, %d starts | load-following %.1f mpg, %d starts (SOC-corrected)', cycles{c}, ...
        Rs.(cycles{c}).th.mpg_corr, Rs.(cycles{c}).th.n_starts, Rs.(cycles{c}).lf.mpg_corr, Rs.(cycles{c}).lf.n_starts));
    nexttile; hold on; grid on; box on;
    for s = 1:2
        R = Rs.(cycles{c}).(ctls{s});
        plot(R.t, R.P_gs / 1e3, 'Color', colors.(ctls{s}), 'LineWidth', 1.4, 'DisplayName', names.(ctls{s}));
    end
    ylabel('Genset DC power [kW]'); legend('Location', 'northeast');
    nexttile; hold on; grid on; box on;
    for s = 1:2
        R = Rs.(cycles{c}).(ctls{s});
        plot(R.t, 100 * R.SOC, 'Color', colors.(ctls{s}), 'LineWidth', 1.6, 'DisplayName', names.(ctls{s}));
    end
    yline(100 * P.ctl.SOC0, 'k:', 'HandleVisibility', 'off');
    ylabel('SOC [%]'); xlabel('Time [s]'); legend('Location', 'southwest');
    xlim(findobj(tl, 'Type', 'axes'), [0 Rt.t(end)]);
    exportgraphics(f, fullfile(resDir, sprintf('ctl_%s.png', cycles{c})), 'Resolution', 150); close(f);
end

% Engine operating points on the BSFC map
GS = P.gs;  E = GS.engine;
[Wm, Tm] = meshgrid(linspace(1000, 6600, 160) * pi/30, linspace(1, GS.k * max(E.ft_torque_Nm), 160));
BS = GS.k * interp2(E.speed_radps, E.torque_Nm, E.fuel_gps, Wm, Tm / GS.k) ./ (Wm .* Tm / 3.6e6);
BS(Tm > GS.k * interp1(E.ft_speed_radps, E.ft_torque_Nm, Wm, 'linear', 0)) = NaN;
f = figure('Visible', 'off', 'Position', [100 100 1100 800]); setLight(f);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact');
for c = 1:2
    for s = 1:2
        R = Rs.(cycles{c}).(ctls{s});
        nexttile; hold on; box on;
        contourf(rpm(Wm), Tm, BS, [200 225 230 240 250 270 300 370 450 600], 'LineColor', [0.5 0.5 0.5], 'LineWidth', 0.3);
        colormap(flipud(parula)); clim([220 450]);
        plot(rpm(GS.ool.w), GS.ool.T, 'k-', 'LineWidth', 1.2);
        m = R.on;
        scatter(rpm(R.w_eng(m)), R.T_eng(m), 10 + 70 * (s == 1), colors.(ctls{s}), 'filled', 'MarkerFaceAlpha', 0.35 + 0.65 * (s == 1), 'MarkerEdgeColor', colors.(ctls{s}) * (s == 2), 'MarkerEdgeAlpha', 0.35 + 0.65 * (s == 1));
        title(sprintf('%s, %s: %d s on, %.1f kW mean', cycles{c}, names.(ctls{s}), round(R.t_on_s), mean(R.P_gs(m)) / 1e3));
        xlim([1000 6600]); ylim([0 1.05 * GS.k * max(E.ft_torque_Nm)]);
        if s == 1, ylabel('Engine torque [N m]'); end
        if c == 2, xlabel('Engine speed [rpm]'); end
    end
end
cb = colorbar; cb.Layout.Tile = 'east'; cb.Label.String = 'Engine BSFC [g/kWh]';
title(tl, 'Engine operating points (dots) on the scaled L15B7 BSFC map; black line = optimal operating line');
exportgraphics(f, fullfile(resDir, 'ctl_operating_points.png'), 'Resolution', 150); close(f);

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
