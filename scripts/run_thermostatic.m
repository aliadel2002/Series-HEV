% Thermostatic control on both cycles.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
ctl = P.ctl.th;
cycles = {'UDDS', 'HWFET'};  rows = {};
for c = 1:2
    W = load(fullfile(resDir, sprintf('wheel_demand_%s.mat', cycles{c})));
    R = simulate_series(W, P, ctl);
    save(fullfile(resDir, sprintf('thermo_%s.mat', cycles{c})), '-struct', 'R');
    kWh = @(p) sum(p) * R.dt / 3.6e6;
    bus_err = R.E.gs_dc + kWh(R.P_b) - kWh(R.P_dc);
    rows(end+1, :) = {cycles{c}, R.dist_km, R.fuel_g, R.mpg, R.dSOC * 100, R.fuel_corr_g, R.mpg_corr, ...
        R.n_starts, R.t_on_s, R.Ah_throughput, R.kWh_throughput, 100 * R.SOC_min, 100 * R.SOC_max, ...
        R.I_max, R.I_min, R.E.regen_dc, R.E.friction, R.short_power_s, bus_err};

    f = figure('Visible', 'off', 'Position', [100 100 1000 720]); setLight(f);
    tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact');
    nexttile; plot(R.t, R.v * 3.6, 'k', 'LineWidth', 1); grid on; ylabel('Speed [km/h]');
    title(sprintf('%s, thermostatic: %.1f mpg (%.1f mpg SOC-corrected), %d starts', cycles{c}, R.mpg, R.mpg_corr, R.n_starts));
    nexttile; hold on; grid on; box on;
    plot(R.t, R.P_dc / 1e3, 'Color', [0.55 0.55 0.55], 'LineWidth', 0.8);
    plot(R.t, R.P_gs / 1e3, 'r', 'LineWidth', 1.6);
    plot(R.t, R.P_b / 1e3, 'b', 'LineWidth', 0.8);
    ylabel('Power [kW]'); legend('DC bus demand', 'Genset', 'Battery', 'Location', 'northwest', 'NumColumns', 3);
    nexttile; hold on; grid on; box on;
    yregion(100 * ctl.SOC_on, 100 * ctl.SOC_off, 'FaceColor', [0.3 0.7 0.3], 'FaceAlpha', 0.12);
    plot(R.t, 100 * R.SOC, 'b', 'LineWidth', 1.6);
    yline(100 * ctl.SOC0, 'k:');
    ylabel('SOC [%]'); xlabel('Time [s]');
    legend(sprintf('Hysteresis band %.0f-%.0f %%', 100 * ctl.SOC_on, 100 * ctl.SOC_off), 'SOC', 'Location', 'southwest');
    ylim([100 * ctl.SOC_on - 6, 100 * ctl.SOC_off + 6]);
    xlim(findobj(tl, 'Type', 'axes'), [0 R.t(end)]);
    exportgraphics(f, fullfile(resDir, sprintf('thermo_%s.png', cycles{c})), 'Resolution', 150); close(f);
end
T = cell2table(rows, 'VariableNames', {'cycle', 'distance_km', 'fuel_g', 'mpg', 'dSOC_pct', 'fuel_corr_g', ...
    'mpg_corr', 'engine_starts', 'engine_on_s', 'battery_Ah', 'battery_kWh', 'SOC_min_pct', 'SOC_max_pct', ...
    'I_max_A', 'I_min_A', 'regen_dc_kWh', 'friction_kWh', 'unmet_demand_s', 'bus_balance_err_kWh'});
writetable(T, fullfile(resDir, 'thermo_summary.csv'));  disp(T);
fprintf('Genset on point: %.1f kW DC, %.0f rpm, %.0f N m, %.3f g/s\n', ctl.P_on/1e3, P.gs.best.w*30/pi, P.gs.best.T, P.gs.best.fuel);

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
