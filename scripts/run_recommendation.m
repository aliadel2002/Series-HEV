% Recommended design, loss breakdown and highway penalty.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
W = struct();
W.UDDS  = load(fullfile(resDir, 'wheel_demand_UDDS.mat'));
W.HWFET = load(fullfile(resDir, 'wheel_demand_HWFET.mat'));
P.sweep = struct('dSOC_max', 0.05, 'grade_genset_only', true);
Pm = P;  Pm.massmodel.on = true;
OPT = load(fullfile(resDir, 'opt_results.mat'), 'R');
SW  = load(fullfile(resDir, 'sweep_results.mat'), 'T', 'best');
cyc = {'UDDS', 'HWFET'};

% Recommended design
x_rec = [85 58 2 7.0 0.50 0.06];
[o_rec, D_rec, Q] = opt_objective(x_rec, 'th', P, W);
[o_recm, D_recm]  = opt_objective(x_rec, 'th', Pm, W);
assert(all(o_rec.Ineq <= 1e-9), 'run_recommendation: the recommended design is infeasible.');
for c = 1:2
    Rr.(cyc{c}) = simulate_series(W.(cyc{c}), Q, Q.ctl.th);
    Rn.(cyc{c}) = simulate_series(W.(cyc{c}), P, P.ctl.th);
end

% Comparison table: nominal, grid best, optimizer best, recommended
x_nom  = [P.mot.P_pk/1e3, P.gs.P_dc_rated/1e3, P.bat.Np, P.G, P.ctl.th.SOC_on, P.ctl.th.SOC_off - P.ctl.th.SOC_on];
gb = SW.T(SW.best.th, :);
x_grid = [gb.P_mot_kW, gb.P_gs_kW, gb.N_p, gb.G, P.ctl.th.SOC_on, P.ctl.th.SOC_off - P.ctl.th.SOC_on];
ig = find(strcmp({OPT.R.alg}, 'ga') & strcmp({OPT.R.ctl}, 'th'), 1);
x_ga   = OPT.R(ig).x;
cand = {'nominal (baseline)', x_nom; 'grid sweep best', x_grid; 'optimizer best (ga)', x_ga; 'recommended', x_rec};
rows = cell(size(cand, 1), 14);
for i = 1:size(cand, 1)
    x = cand{i, 2};
    [o1, D1] = opt_objective(x, 'th', P, W);
    [o2, D2] = opt_objective(x, 'th', Pm, W);
    rows(i, :) = {cand{i, 1}, x(1), x(2), round(x(3)), x(4), 100 * x(5), 100 * (x(5) + x(6)), D1.t60, ...
        100 / o1.Fval, all(o1.Ineq <= 1e-9), D2.m, D2.t60, 100 / o2.Fval, all(o2.Ineq <= 1e-9)};
end
Tc = cell2table(rows, 'VariableNames', {'design', 'P_mot_kW', 'P_gs_kW', 'N_p', 'G', 'SOC_on_pct', ...
    'SOC_off_pct', 't0_60_s', 'mpg_comb_1500kg', 'feasible_1500kg', 'mass_model_kg', 't0_60_mass_model_s', ...
    'mpg_comb_mass_model', 'feasible_mass_model'});
writetable(Tc, fullfile(resDir, 'rec_compare.csv'));  disp(Tc);

% Specification table
M = Q.mot;  GS = Q.gs;  B = Q.bat;  th = Q.ctl.th;  rpm = 30 / pi;
Voc40 = interp1(B.SOC_bp, B.OCV_tb, B.SOC_min);
P_dis40 = min((Voc40 - B.R_dis * B.I_max_dis) * B.I_max_dis, Voc40^2 / (4 * B.R_dis));
spec = {
    'Traction motor (PMSM)', 'peak / continuous power', sprintf('%.0f / %.0f', M.P_pk/1e3, M.P_cont/1e3), 'kW'
    '', 'peak / continuous torque', sprintf('%.0f / %.0f', M.T_pk, M.T_cont), 'N m'
    '', 'base / maximum speed', sprintf('%.0f / %.0f', M.w_b * rpm, M.n_max), 'rpm'
    'Traction inverter', 'two-level IGBT (Infineon FS400R07A1E3 data): V_on, R_on per device / f_sw', sprintf('%g V, %.2f mohm / %g kHz', Q.inv.V_on, 1e3 * Q.inv.R_on, Q.inv.f_sw/1e3), '-'
    'Engine-generator set', 'DC rating', sprintf('%.0f', GS.P_dc_rated/1e3), 'kW'
    '', 'engine (Honda L15B7 map scaled by k)', sprintf('k = %.3f, %.1f kW, %.2f L equivalent', GS.k, GS.P_eng_max/1e3, GS.disp_L), '-'
    '', 'best point (DC power, speed, fuel-to-DC)', sprintf('%.1f kW, %.0f rpm, %.0f g/kWh (%.1f %%)', GS.best.P_dc/1e3, GS.best.w * rpm, GS.best.bsfc_dc, 100 * GS.best.eta), '-'
    'Battery (NiMH power cells)', 'layout, energy / capacity', sprintf('%d cells in series x %d strings (%.1f V), %.2f kWh / %.1f Ah', B.Ns, B.Np, B.Ns * 1.2, B.E_kWh, B.Q_Ah), '-'
    '', 'R discharge / charge', sprintf('%.3f / %.3f', B.R_dis, B.R_ch), 'ohm'
    '', 'current limits discharge / charge', sprintf('%.0f / %.0f', B.I_max_dis, B.I_max_ch), 'A'
    '', 'discharge power at 40 % SOC, SOC window', sprintf('%.0f kW, %.0f-%.0f %%', P_dis40/1e3, 100 * B.SOC_min, 100 * B.SOC_max), '-'
    'Driveline', 'final-drive ratio G, wheel radius', sprintf('%.1f, %.2f m', Q.G, Q.r), '-'
    'Control strategy', 'thermostatic: genset on at / off at', sprintf('SOC %.0f %% / %.0f %%, %.1f kW (best point)', 100 * th.SOC_on, 100 * th.SOC_off, th.P_on/1e3), '-'
    'Performance', '0-60 mph (target <= 9 s)', sprintf('%.2f', D_rec.t60), 's'
    '', '130 km/h: DC power needed / genset rating', sprintf('%.1f / %.0f', D_rec.P_dc_top/1e3, GS.P_dc_rated/1e3), 'kW'
    '', '100 km/h on 5 deg: DC power needed / genset rating', sprintf('%.1f / %.0f', D_rec.P_dc_grade/1e3, GS.P_dc_rated/1e3), 'kW'
    '', 'top speed (motor maximum speed)', sprintf('%.0f', D_rec.v_max_kmh), 'km/h'
    'Fuel economy (1500 kg)', 'UDDS / HWFET / combined, SOC-corrected', sprintf('%.1f / %.1f / %.1f', D_rec.th.mpg_c_u, D_rec.th.mpg_c_h, D_rec.th.mpg_c), 'mpg'
    '', 'UDDS / HWFET / combined, raw', sprintf('%.1f / %.1f / %.1f', D_rec.th.mpg_u, D_rec.th.mpg_h, D_rec.th.mpg), 'mpg'
    '', 'end SOC - start SOC (UDDS / HWFET)', sprintf('%+.1f / %+.1f', 100 * D_rec.th.dSOC_u, 100 * D_rec.th.dSOC_h), '%'
    '', 'engine starts (UDDS / HWFET)', sprintf('%d / %d', D_rec.th.starts_u, D_rec.th.starts_h), '-'
    'Mass sensitivity', 'mass, combined mpg with mass growing with size', sprintf('%.0f kg, %.1f', D_recm.m, D_recm.th.mpg_c), '-'
    };
Ts = cell2table(spec, 'VariableNames', {'component', 'quantity', 'value', 'unit'});
writetable(Ts, fullfile(resDir, 'rec_spec.csv'));  disp(Ts);

% Where the fuel energy goes: nominal vs recommended
cats = {'Engine', 'Generator + rectifier', 'Battery', 'Inverter', 'Motor', 'Final drive', 'Wheel traction (net of regen)'};
L = struct();
for c = 1:2
    L.(cyc{c}) = [loss_split(Rn.(cyc{c}), P); loss_split(Rr.(cyc{c}), Q)];
end
f = figure('Visible', 'off', 'Position', [100 100 1150 520]); setLight(f);
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cmap = [0.80 0.30 0.20; 0.95 0.60 0.25; 0.60 0.45 0.75; 0.30 0.55 0.85; 0.20 0.70 0.75; 0.55 0.55 0.55; 0.30 0.65 0.35];
for c = 1:2
    ax = nexttile; hold(ax, 'on'); box(ax, 'on'); grid(ax, 'on');
    Y = L.(cyc{c});
    hb = barh(ax, 1:2, Y, 'stacked', 'BarWidth', 0.55);
    for j = 1:numel(hb), hb(j).FaceColor = cmap(j, :); hb(j).DisplayName = cats{j}; end
    for i = 1:2
        x0 = 0;
        for j = 1:size(Y, 2)
            if Y(i, j) / sum(Y(i, :)) > 0.045
                text(ax, x0 + Y(i, j) / 2, i, sprintf('%.2f', Y(i, j)), 'HorizontalAlignment', 'center', ...
                    'FontSize', 8, 'Color', 'w', 'FontWeight', 'bold');
            end
            x0 = x0 + Y(i, j);
        end
        text(ax, x0 + 0.02 * max(sum(Y, 2)), i, sprintf('%.2f kWh', x0), 'FontSize', 8.5, 'VerticalAlignment', 'middle');
    end
    set(ax, 'YTick', 1:2, 'YTickLabel', {'Nominal', 'Recommended'}, 'YDir', 'reverse');
    xlim(ax, [0 1.25 * max(sum(Y, 2))]);  ylim(ax, [0.4 2.6]);
    xlabel(ax, 'SOC-corrected fuel energy over the cycle [kWh]');
    title(ax, sprintf('%s: %.1f mpg nominal, %.1f mpg recommended (SOC-corrected)', cyc{c}, ...
        Rn.(cyc{c}).mpg_corr, Rr.(cyc{c}).mpg_corr));
end
lg = legend(ax, 'Orientation', 'horizontal', 'NumColumns', 4);  lg.Layout.Tile = 'south';
title(tl, 'Where the SOC-corrected fuel energy goes (losses plus net wheel traction)');
exportgraphics(f, fullfile(resDir, 'rec_losses.png'), 'Resolution', 150); close(f);

% Recommended design on both cycles
f = figure('Visible', 'off', 'Position', [100 100 1150 720]); setLight(f);
tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for c = 1:2
    R = Rr.(cyc{c});
    ax = nexttile(c); plot(ax, R.t, R.v * 3.6, 'k', 'LineWidth', 1); grid(ax, 'on');
    ylabel(ax, 'Speed [km/h]');  title(ax, sprintf('%s: %.1f mpg, %d engine start%s, %.0f s on', cyc{c}, R.mpg_corr, R.n_starts, repmat('s', 1, R.n_starts ~= 1), R.t_on_s));
    ax = nexttile(c + 2); hold(ax, 'on'); grid(ax, 'on');
    plot(ax, R.t, R.P_dc / 1e3, 'Color', [0.55 0.55 0.55], 'DisplayName', 'DC bus demand');
    plot(ax, R.t, R.P_gs / 1e3, 'Color', [0.85 0.2 0.1], 'LineWidth', 1.4, 'DisplayName', 'Genset');
    ylabel(ax, 'Power [kW]');  if c == 1, legend(ax, 'Location', 'northeast'); end
    ax = nexttile(c + 4); hold(ax, 'on'); grid(ax, 'on');
    plot(ax, R.t, 100 * R.SOC, 'Color', [0.1 0.35 0.85], 'LineWidth', 1.5);
    yline(ax, 100 * th.SOC_on, ':', 'on', 'LabelHorizontalAlignment', 'left');
    yline(ax, 100 * th.SOC_off, ':', 'off', 'LabelHorizontalAlignment', 'left');
    ylim(ax, [100 * th.SOC_on - 4, 100 * th.SOC_off + 4]);  ylabel(ax, 'SOC [%]');  xlabel(ax, 'Time [s]');
    xlim(findobj(tl, 'Type', 'axes'), 'tight');
end
title(tl, sprintf('Recommended design: %g kW motor, %g kW genset, %s battery (%.2f kWh), G = %g, thermostatic SOC %g-%g %%', ...
    x_rec(1), x_rec(2), B.layout, B.E_kWh, x_rec(4), 100 * th.SOC_on, 100 * th.SOC_off));
exportgraphics(f, fullfile(resDir, 'rec_cycles.png'), 'Resolution', 150); close(f);

% Highway double-conversion penalty
Hrows = {};
pen = struct();
for c = 1:2
    R = Rr.(cyc{c});  w = W.(cyc{c});  dt = R.dt;
    E_fuel  = R.E.fuel;
    E_shaft = sum(R.T_eng .* R.w_eng) * dt / 3.6e6;
    E_dc    = R.E.gs_dc;
    Pm_mot  = R.T_mot .* R.w_mot;  mot = Pm_mot > 0;
    E_dc_in = sum(R.P_dc(R.P_dc > 0)) * dt / 3.6e6;
    E_mech  = sum(Pm_mot(mot)) * dt / 3.6e6;
    eta_eng = E_shaft / E_fuel;  eta_gr = E_dc / E_shaft;  eta_im = E_mech / E_dc_in;
    eta_conv = eta_gr * eta_im;
    [fuel_dir, clip_s] = direct_drive_fuel(w, Q, GS);
    d_mi = R.dist_km / 1.609344;
    mpg_dir = d_mi / (fuel_dir / 1e3 / P.fuel.kg_per_gal);
    pen.(cyc{c}) = struct('eta_eng', eta_eng, 'eta_gr', eta_gr, 'eta_im', eta_im, 'eta_conv', eta_conv, ...
        'mpg_series', R.mpg_corr, 'mpg_direct', mpg_dir, 'clip_s', clip_s, ...
        'penalty_pct', 100 * (R.fuel_corr_g - fuel_dir) / fuel_dir, ...
        'E_conv_loss', E_shaft - E_dc + sum(R.P_dc(R.P_dc > 0)) * dt / 3.6e6 - E_mech, 'E_fuel', E_fuel);
    Hrows(end+1, :) = {cyc{c}, 100 * eta_eng, 100 * eta_gr, 100 * eta_im, 100 * eta_conv, ...
        pen.(cyc{c}).E_conv_loss, 100 * pen.(cyc{c}).E_conv_loss / E_fuel, R.mpg_corr, mpg_dir, ...
        pen.(cyc{c}).penalty_pct, clip_s};
end
Th = cell2table(Hrows, 'VariableNames', {'cycle', 'eta_engine_pct', 'eta_gen_rect_pct', 'eta_inv_motor_pct', ...
    'eta_double_conversion_pct', 'conversion_loss_kWh', 'conversion_loss_pct_of_fuel', 'mpg_series_corr', ...
    'mpg_direct_drive_ideal', 'series_fuel_penalty_pct', 'direct_drive_power_clipped_s'});
writetable(Th, fullfile(resDir, 'highway_penalty.csv'));  disp(Th);

f = figure('Visible', 'off', 'Position', [100 100 1150 470]); setLight(f);
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile; hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
E = [pen.UDDS.eta_eng pen.UDDS.eta_gr pen.UDDS.eta_im pen.UDDS.eta_conv; ...
     pen.HWFET.eta_eng pen.HWFET.eta_gr pen.HWFET.eta_im pen.HWFET.eta_conv] * 100;
hb = bar(ax, 1:4, E', 'grouped');
hb(1).FaceColor = [0.30 0.55 0.85];  hb(2).FaceColor = [0.85 0.35 0.20];
hb(1).DisplayName = 'UDDS';  hb(2).DisplayName = 'HWFET';
for j = 1:2
    text(ax, hb(j).XEndPoints, hb(j).YEndPoints + 1.5, compose('%.1f', hb(j).YData), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 8);
end
set(ax, 'XTick', 1:4, 'XTickLabel', {'Engine\newline(fuel\rightarrowshaft)', 'Generator\newline+ rectifier', ...
    'Inverter\newline+ motor', 'Both\newlineconversions'}, 'XTickLabelRotation', 0);
ylabel(ax, 'Energy-weighted efficiency over the cycle [%]');  ylim(ax, [0 115]);
legend(ax, 'Location', 'northwest');  title(ax, 'Recommended design: efficiency of each stage');
ax = nexttile; hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
Mg = [pen.UDDS.mpg_series pen.UDDS.mpg_direct; pen.HWFET.mpg_series pen.HWFET.mpg_direct];
hb = bar(ax, 1:2, Mg, 'grouped');
hb(1).FaceColor = [0.85 0.2 0.1];  hb(2).FaceColor = [0.55 0.55 0.55];
hb(1).DisplayName = 'Series HEV (recommended, SOC-corrected)';
hb(2).DisplayName = 'Same engine, direct drive, ideal variable ratio (best case)';
for j = 1:2
    text(ax, hb(j).XEndPoints, hb(j).YEndPoints + 1, compose('%.1f', hb(j).YData), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 8.5);
end
set(ax, 'XTick', 1:2, 'XTickLabel', {sprintf('UDDS (series %+.0f %% fuel)', pen.UDDS.penalty_pct), ...
    sprintf('HWFET (series %+.0f %% fuel)', pen.HWFET.penalty_pct)});
ylabel(ax, 'Fuel economy [mpg]');  ylim(ax, [0 1.3 * max(Mg(:))]);
legend(ax, 'Location', 'northoutside');  title(ax, 'Double-conversion penalty');
exportgraphics(f, fullfile(resDir, 'highway_penalty.png'), 'Resolution', 150); close(f);
save(fullfile(resDir, 'rec_results.mat'), 'x_rec', 'D_rec', 'D_recm', 'Tc', 'Ts', 'Th', 'pen', 'L', 'cats');

function y = loss_split(R, Q)
% Split the SOC-corrected (charge-sustaining) fuel energy into component losses and net wheel traction.
E = R.E;
E_shaft = sum(R.T_eng .* R.w_eng) * R.dt / 3.6e6;
E_fuel_corr = R.fuel_corr_g * Q.fuel.LHV_J_per_g / 3.6e6;
dE_fuel = E_fuel_corr - E.fuel;
eta_eng = E_shaft / E.fuel;
eta_gs  = Q.gs.best.eta;
y = [(E.fuel - E_shaft) + (1 - eta_eng) * dE_fuel, ...
     (E_shaft - E.gs_dc) + (eta_eng - eta_gs) * dE_fuel, ...
     E.bat_loss, E.inv_loss, E.mot_loss, E.fd_loss, ...
     E.wheel_pos - E.wheel_brake + E.friction];
if abs(sum(y) - E_fuel_corr) > 1e-3 * E_fuel_corr
    warning('loss_split: energy balance off by %.3g kWh', sum(y) - E_fuel_corr);
end
end

function [fuel_g, clip_s] = direct_drive_fuel(w, Q, GS)
% Fuel if the engine drove the wheels directly.
Pw = max(w.F_trac .* w.v, 0);  Pw(w.v <= 0.05) = 0;
Pe = Pw / Q.eta_fd;
G = GS.grid;  PM = G.T .* G.w;
Pq = (0.25e3 : 0.25e3 : max(PM(:)))';  fq = inf(size(Pq));
for j = 1:size(PM, 2)
    pc = PM(:, j);  ok = [true; diff(pc) > 0];
    pc = pc(ok);  fc = G.fuel(ok, j);
    if numel(pc) < 2, continue; end
    in = Pq >= pc(1) & Pq <= pc(end);
    fq(in) = min(fq(in), interp1(pc, fc, Pq(in)));
end
ok = isfinite(fq);  Pq = Pq(ok);  fq = fq(ok);
clip_s = sum(Pe > Pq(end)) * w.dt;
Pe = min(Pe, Pq(end));
fuel = zeros(size(Pe));  on = Pe > 0;
fuel(on) = interp1(Pq, fq, max(Pe(on), Pq(1)), 'linear');
fuel_g = sum(fuel) * w.dt;
end

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
