% Fuel economy and energy flow of the nominal design.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
cycles = {'UDDS', 'HWFET'};  ctls = {'th', 'lf'};
names  = struct('th', 'Thermostatic', 'lf', 'Load-following');
colors = struct('th', [0.85 0.2 0.1], 'lf', [0.1 0.35 0.85]);
w_city = 0.55;  w_hwy = 0.45;
combine = @(m_city, m_hwy) 1 ./ (w_city ./ m_city + w_hwy ./ m_hwy);

% Simulate 2 controllers x 2 cycles
Rs = struct();
for c = 1:2
    W = load(fullfile(resDir, sprintf('wheel_demand_%s.mat', cycles{c})));
    for s = 1:2
        Rs.(cycles{c}).(ctls{s}) = simulate_series(W, P, P.ctl.(ctls{s}));
    end
end

% Energy balance
sinkNames = {'gs_loss', 'bat_loss', 'bat_dchem', 'inv_loss', 'mot_loss', 'fd_loss', 'friction', 'wheel_pos'};
fprintf('\nEnergy balance [kWh]  (residual = fuel + wheel braking - sum of sinks)\n');
for c = 1:2
    for s = 1:2
        R = Rs.(cycles{c}).(ctls{s});  E = R.E;
        sinks = sum(cellfun(@(n) E.(n), sinkNames));
        res = E.fuel + E.wheel_brake - sinks;
        Voc = interp1(P.bat.SOC_bp, P.bat.OCV_tb, R.SOC);
        dchem_exact = -sum(Voc .* P.bat.eta_coul .* R.I_b) * R.dt / 3.6e6;
        res_exact = res + E.bat_dchem - dchem_exact;
        dc_res = (sum(R.P_gs) + sum(R.P_b) - sum(R.P_dc)) * R.dt / 3.6e6;
        Rs.(cycles{c}).(ctls{s}).bal = struct('res', res, 'res_exact', res_exact, 'dc_res', dc_res, ...
            'dchem_exact', dchem_exact);
        fprintf('  %-5s %-14s fuel %.3f  braking %.3f  sinks %.3f  residual %+.2e (%.4f %% of fuel)  exact-OCV residual %+.2e  DC-bus residual %+.1e\n', ...
            cycles{c}, names.(ctls{s}), E.fuel, E.wheel_brake, sinks, res, 100 * res / E.fuel, res_exact, dc_res);
    end
end

% Summary table
rows = {};
for s = 1:2
    for c = 1:2
        R = Rs.(cycles{c}).(ctls{s});  E = R.E;
        rows(end+1, :) = {names.(ctls{s}), cycles{c}, R.dist_km, R.fuel_g, R.mpg, R.fuel_corr_g, R.mpg_corr, ...
            100 * R.dSOC, 100 * R.SOC_min, 100 * R.SOC_max, R.n_starts, R.t_on_s, R.short_power_s, ...
            E.fuel, E.gs_loss, E.gs_dc, E.bat_loss, E.bat_dchem, E.inv_loss, E.mot_loss, E.fd_loss, ...
            E.wheel_brake, E.wheel_brake - E.friction, E.friction, E.wheel_pos, R.bal.res};
    end
    Ru = Rs.UDDS.(ctls{s});  Rh = Rs.HWFET.(ctls{s});
    rows(end+1, :) = [{names.(ctls{s}), 'Combined', NaN, NaN, combine(Ru.mpg, Rh.mpg), NaN, ...
        combine(Ru.mpg_corr, Rh.mpg_corr)}, num2cell(NaN(1, 19))];
end
T = cell2table(rows, 'VariableNames', {'controller', 'cycle', 'distance_km', 'fuel_g', 'mpg', 'fuel_corr_g', ...
    'mpg_corr', 'dSOC_pct', 'SOC_min_pct', 'SOC_max_pct', 'engine_starts', 'engine_on_s', 'unmet_demand_s', ...
    'E_fuel_kWh', 'E_genset_loss_kWh', 'E_genset_dc_kWh', 'E_battery_loss_kWh', 'E_battery_stored_kWh', ...
    'E_inverter_loss_kWh', 'E_motor_loss_kWh', 'E_final_drive_loss_kWh', 'E_wheel_braking_kWh', ...
    'E_regen_recovered_kWh', 'E_friction_brake_kWh', 'E_wheel_traction_kWh', 'E_balance_residual_kWh'});
writetable(T, fullfile(resDir, 'baseline_summary.csv'));
disp(T(:, 1:13));

mc = struct();
for s = 1:2
    mc.(ctls{s}) = combine(Rs.UDDS.(ctls{s}).mpg_corr, Rs.HWFET.(ctls{s}).mpg_corr);
end
[~, ib] = max([mc.th, mc.lf]);
fprintf('Combined SOC-corrected MPG: thermostatic %.1f, load-following %.1f -> baseline: %s\n', ...
    mc.th, mc.lf, names.(ctls{ib}));

% Energy flow, 2 cycles x 2 controllers
cSrc = [0.20 0.45 0.75];  cLoss = [0.85 0.33 0.20];  cTot = [0.45 0.45 0.45];  cGain = [0.25 0.62 0.35];
f = figure('Visible', 'off', 'Position', [100 100 1350 900]); setLight(f);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for c = 1:2
    for s = 1:2
        E = Rs.(cycles{c}).(ctls{s}).E;
        st = {'Fuel (LHV)',                 E.fuel,              'src'
              'Genset loss',               -E.gs_loss,           'loss'
              'Genset DC output',           NaN,                 'tot'
              'Battery loss',              -E.bat_loss,          'loss'
              'Battery \DeltaSOC (+ drawn, - stored)', -E.bat_dchem,         'chg'
              'Braking energy at wheels',   E.wheel_brake,       'gain'
              'Friction braking',          -E.friction,          'loss'
              'Inverter loss',             -E.inv_loss,          'loss'
              'Motor loss',                -E.mot_loss,          'loss'
              'Final-drive loss',          -E.fd_loss,           'loss'
              'Wheel traction',             NaN,                 'tot'};
        n = size(st, 1);  lo = zeros(n, 1);  hi = zeros(n, 1);  la = zeros(n, 1);  lvl = 0;
        for k = 1:n
            d = st{k, 2};
            if isnan(d), lo(k) = 0; hi(k) = lvl; else, lo(k) = min(lvl, lvl + d); hi(k) = max(lvl, lvl + d); lvl = lvl + d; end
            la(k) = lvl;
        end
        res = lvl - E.wheel_pos;
        ax = nexttile; hold(ax, 'on'); box(ax, 'on'); grid(ax, 'on'); ax.YDir = 'reverse';
        xmax = 1.25 * max(Rs.(cycles{c}).th.E.fuel, Rs.(cycles{c}).lf.E.fuel);
        for k = 1:n
            switch st{k, 3}
                case 'src',  col = cSrc;
                case 'tot',  col = cTot;
                case 'gain', col = cGain;
                case 'loss', col = cLoss;
                case 'chg',  if st{k, 2} >= 0, col = cGain; else, col = cLoss; end
            end
            rectangle(ax, 'Position', [lo(k), k - 0.35, max(hi(k) - lo(k), 1e-6), 0.7], ...
                'FaceColor', col, 'EdgeColor', 'none');
            if k < n, plot(ax, [la(k) la(k)], [k + 0.35, k + 0.65], 'Color', [0.6 0.6 0.6], 'LineWidth', 0.6); end
            d = st{k, 2};  if isnan(d), txt = sprintf('%.3f', hi(k)); else, txt = sprintf('%+.3f', d); end
            text(ax, hi(k) + 0.012 * xmax, k, txt, 'FontSize', 8.5, 'VerticalAlignment', 'middle');
        end
        set(ax, 'YTick', 1:n, 'YTickLabel', st(:, 1), 'TickLabelInterpreter', 'tex', 'FontSize', 9);
        xlim(ax, [0 xmax]);  ylim(ax, [0.4, n + 0.6]);
        if c == 2, xlabel(ax, 'Energy [kWh]'); end
        if s == 2, ax.YTickLabel = repmat({''}, n, 1); end
        title(ax, sprintf('%s, %s: residual %+.1e kWh', cycles{c}, names.(ctls{s}), res), 'FontSize', 10);
    end
end
title(tl, 'Baseline energy flow over each cycle (losses red, sources blue/green, running totals grey)');
exportgraphics(f, fullfile(resDir, 'baseline_energy_flow.png'), 'Resolution', 150); close(f);

% SOC trajectories
f = figure('Visible', 'off', 'Position', [100 100 1000 720]); setLight(f);
tl = tiledlayout(f, 2, 1, 'TileSpacing', 'compact');
for c = 1:2
    ax = nexttile; hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
    yyaxis(ax, 'right');
    area(ax, Rs.(cycles{c}).th.t, Rs.(cycles{c}).th.v * 3.6, 'FaceColor', [0.85 0.85 0.85], ...
        'EdgeColor', 'none', 'FaceAlpha', 0.6, 'HandleVisibility', 'off');
    ylabel(ax, 'Speed [km/h]');  ylim(ax, [0 450]);  ax.YAxis(2).Color = [0.45 0.45 0.45];
    yticks(ax, 0:50:100);
    yyaxis(ax, 'left');
    for s = 1:2
        R = Rs.(cycles{c}).(ctls{s});
        plot(ax, R.t, 100 * R.SOC, '-', 'Color', colors.(ctls{s}), 'LineWidth', 1.6, ...
            'DisplayName', sprintf('%s (\\DeltaSOC %+.1f %%)', names.(ctls{s}), 100 * R.dSOC));
    end
    yline(ax, 100 * P.ctl.th.SOC_on,  ':', 'Color', colors.th, 'HandleVisibility', 'off');
    yline(ax, 100 * P.ctl.th.SOC_off, ':', 'Color', colors.th, 'HandleVisibility', 'off');
    yline(ax, 100 * P.ctl.SOC0, 'k--', 'HandleVisibility', 'off');
    ylim(ax, [44 68]);  ylabel(ax, 'SOC [%]');  ax.YAxis(1).Color = 'k';
    xlim(ax, [0 Rs.(cycles{c}).th.t(end)]);
    legend(ax, 'Location', 'northoutside', 'NumColumns', 2);
    title(ax, sprintf('%s: SOC (dotted = thermostatic on/off thresholds, dashed = initial SOC, grey = speed)', cycles{c}));
    if c == 2, xlabel(ax, 'Time [s]'); end
end
exportgraphics(f, fullfile(resDir, 'baseline_soc.png'), 'Resolution', 150); close(f);

% MPG bars
f = figure('Visible', 'off', 'Position', [100 100 900 480]); setLight(f);
ax = axes(f); hold(ax, 'on'); box(ax, 'on'); grid(ax, 'on');
grp = {'UDDS', 'HWFET', 'Combined'};
M = zeros(3, 4);
for s = 1:2
    Ru = Rs.UDDS.(ctls{s});  Rh = Rs.HWFET.(ctls{s});
    M(:, 2*s-1) = [Ru.mpg; Rh.mpg; combine(Ru.mpg, Rh.mpg)];
    M(:, 2*s)   = [Ru.mpg_corr; Rh.mpg_corr; combine(Ru.mpg_corr, Rh.mpg_corr)];
end
hb = bar(ax, 1:3, M, 'grouped', 'BarWidth', 0.85);
cols = {colors.th * 0.4 + 0.6, colors.th, colors.lf * 0.4 + 0.6, colors.lf};
lbls = {'Thermostatic, raw', 'Thermostatic, SOC-corrected', 'Load-following, raw', 'Load-following, SOC-corrected'};
for j = 1:4
    hb(j).FaceColor = cols{j};  hb(j).DisplayName = lbls{j};
    text(ax, hb(j).XEndPoints, hb(j).YEndPoints + 0.8, compose('%.1f', hb(j).YData), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 8.5);
end
set(ax, 'XTick', 1:3, 'XTickLabel', grp);  ylabel(ax, 'Fuel economy [mpg]');
ylim(ax, [0 1.25 * max(M(:))]);
legend(ax, 'Location', 'northoutside', 'NumColumns', 2);
title(ax, 'Baseline fuel economy (combined = 1/(0.55/MPG_{city} + 0.45/MPG_{hwy}))');
exportgraphics(f, fullfile(resDir, 'baseline_mpg.png'), 'Resolution', 150); close(f);

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
