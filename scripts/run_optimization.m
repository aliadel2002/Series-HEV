% Global optimization of the design with surrogateopt and ga.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
W = struct();
W.UDDS  = load(fullfile(resDir, 'wheel_demand_UDDS.mat'));
W.HWFET = load(fullfile(resDir, 'wheel_demand_HWFET.mat'));
P.sweep = struct('dSOC_max', 0.05, 'grade_genset_only', true);
SW = load(fullfile(resDir, 'sweep_results.mat'), 'Sm', 'T');
n_grid = height(SW.T);
par = false;
try
    if isempty(gcp('nocreate')), parpool('Processes', min(8, feature('numcores'))); end
    par = true;
catch
    fprintf('No parallel pool; running serially.\n');
end

% Problem bounds
lb_hw = [70 30 1 6];   ub_hw = [130 80 4 8.5];
bnd = struct();
bnd.th = struct('lb', [lb_hw 0.42 0.02], 'ub', [ub_hw 0.60 0.20]);
bnd.lf = struct('lb', [lb_hw 50 10],     'ub', [ub_hw 400 120]);
x0 = struct();
x0.th  = [P.mot.P_pk/1e3, P.gs.P_dc_rated/1e3, P.bat.Np, P.G, P.ctl.th.SOC_on, P.ctl.th.SOC_off - P.ctl.th.SOC_on];
x0.lf  = [P.mot.P_pk/1e3, P.gs.P_dc_rated/1e3, P.bat.Np, P.G, P.ctl.lf.K_soc/1e3, P.ctl.lf.tau_avg];
n_eval = 1000;
ga_pop = 60;  ga_gen = 25;
if exist('opt_quick', 'var') && opt_quick, n_eval = 24; ga_pop = 8; ga_gen = 2; end

Pm46 = P;  Pm46.massmodel.on = true;
Pm75 = Pm46;  Pm75.massmodel.kg_per_kWh_bat = 1000 / 75;
runs = struct('name', {'surrogateopt, thermostatic', 'surrogateopt, load-following', 'ga, thermostatic', ...
                       'surrogateopt, thermostatic, mass model 46 Wh/kg', 'surrogateopt, thermostatic, mass model 75 Wh/kg'}, ...
              'alg', {'surrogateopt', 'surrogateopt', 'ga', 'surrogateopt', 'surrogateopt'}, ...
              'ctl', {'th', 'lf', 'th', 'th', 'th'}, ...
              'P', {P, P, P, Pm46, Pm75}, ...
              'Np_ub', {4, 4, 4, 6, 6});

% Optimization runs
R = struct([]);
for k = 1:numel(runs)
    rk = runs(k);  ctl = rk.ctl;  lb = bnd.(ctl).lb;  ub = bnd.(ctl).ub;  ub(3) = rk.Np_ub;
    fun = @(x) opt_objective(x, ctl, rk.P, W);
    rng(k, 'twister');
    fprintf('\n===== run %d: %s =====\n', k, rk.name);
    t0 = tic;
    switch rk.alg
        case 'surrogateopt'
            opts = optimoptions('surrogateopt', 'MaxFunctionEvaluations', n_eval, 'UseParallel', par, ...
                'InitialPoints', x0.(ctl), 'Display', 'off', 'PlotFcn', [], 'ConstraintTolerance', 1e-6);
            [xb, fb, ~, outp, trials] = surrogateopt(fun, lb, ub, 3, opts);
            F = trials.Fval(:);  G = trials.Ineq;  ne = outp.funccount;
            feas = all(G <= 1e-9, 2);
            Fm = F;  Fm(~feas) = Inf;  fbest = cummin(Fm);
            hist = [(1:numel(F))', fbest];
        case 'ga'
            pen = @(x) opt_penalized(x, ctl, rk.P, W);
            opts = optimoptions('ga', 'PopulationSize', ga_pop, 'MaxGenerations', ga_gen, 'UseParallel', par, ...
                'InitialPopulationMatrix', x0.(ctl), 'Display', 'off', 'OutputFcn', @ga_log);
            ga_log([], [], 'reset');
            [xb, fb, ~, outp] = ga(pen, numel(lb), [], [], [], [], lb, ub, [], 3, opts);
            ne = outp.funccount;  hist = ga_log([], [], 'get');  trials = [];
    end
    wall = toc(t0);
    [o, D, Q] = opt_objective(xb, ctl, rk.P, W);
    R(k).name = rk.name;  R(k).alg = rk.alg;  R(k).ctl = ctl;  R(k).x = xb;  R(k).fval = o.Fval;
    R(k).ineq = o.Ineq;  R(k).feasible = all(o.Ineq <= 1e-9);  R(k).D = D;  R(k).n_eval = ne;
    R(k).wall_min = wall / 60;  R(k).hist = hist;  R(k).trials = trials;  R(k).mass_model = rk.P.massmodel.on;
    R(k).kg_per_kWh = rk.P.massmodel.kg_per_kWh_bat;
    fprintf('%s: %.2f mpg combined (feasible %d), x = %s, %d evaluations, %.1f min\n', rk.name, ...
        100 / o.Fval, R(k).feasible, mat2str(xb, 4), ne, wall / 60);
end

% Summary table
rows = {};
E_str = make_battery([], P.bat.cell, 1).E_kWh;
addrow = @(rows, name, alg, ctl, mm, ne, wall, x, D, C, feas) [rows; {name, alg, ctl, mm, ne, wall, ...
    x(1), x(2), round(x(3)), round(x(3)) * E_str, x(4), x(5), x(6), D.m, D.t60, C.mpg_c_u, C.mpg_c_h, C.mpg_c, 100 * C.dSOC_u, 100 * C.dSOC_h, feas}];
for k = 1:numel(R)
    mm = 'off';  if R(k).mass_model, mm = sprintf('%.0f Wh/kg', 1000 / R(k).kg_per_kWh); end
    rows = addrow(rows, R(k).name, R(k).alg, R(k).ctl, mm, R(k).n_eval, R(k).wall_min, R(k).x, R(k).D, R(k).D.(R(k).ctl), R(k).feasible);
end
for s = {'th', 'lf'}
    b = SW.Sm(strcmp(SW.Sm.design, 'best feasible') & strcmp(SW.Sm.controller, ctl_name(s{1})), :);
    c0 = x0.(s{1});
    rows(end+1, :) = {sprintf('grid sweep best, %s', lower(ctl_name(s{1}))), 'grid', s{1}, 'off', n_grid, NaN, ...
        b.P_mot_kW, b.P_gs_kW, round(b.E_bat_kWh / E_str), b.E_bat_kWh, b.G, c0(5), c0(6), P.m, b.t0_60_s, b.mpg_UDDS_corr, b.mpg_HWFET_corr, ...
        b.mpg_comb_corr, NaN, NaN, b.feasible};
end
T = cell2table(rows, 'VariableNames', {'run', 'algorithm', 'controller', 'mass_model', 'evaluations', 'wall_min', ...
    'P_mot_kW', 'P_gs_kW', 'N_p', 'E_bat_kWh', 'G', 'ctl_param1', 'ctl_param2', 'mass_kg', 't0_60_s', ...
    'mpg_UDDS_corr', 'mpg_HWFET_corr', 'mpg_comb_corr', 'dSOC_UDDS_pct', 'dSOC_HWFET_pct', 'feasible'});
writetable(T, fullfile(resDir, 'opt_summary.csv'));  disp(T);
save(fullfile(resDir, 'opt_results.mat'), 'R', 'T', 'bnd', 'x0');

% Convergence figure
f = figure('Visible', 'off', 'Position', [100 100 1000 520]); setLight(f);
ax = axes(f); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
cols = {[0.85 0.2 0.1], [0.1 0.35 0.85], [0.95 0.6 0.1], [0.45 0.25 0.65], [0.2 0.6 0.35]};
for k = 1:numel(R)
    h = R(k).hist;  ok = isfinite(h(:, 2));
    stairs(ax, h(ok, 1), 100 ./ h(ok, 2), '-', 'Color', cols{k}, 'LineWidth', 1.6, 'DisplayName', R(k).name);
end
sb = SW.Sm(strcmp(SW.Sm.design, 'best feasible'), :);
for i = 1:height(sb)
    yline(ax, sb.mpg_comb_corr(i), ':', sprintf('grid best, %s (%d designs)', lower(sb.controller{i}), n_grid), ...
        'LabelHorizontalAlignment', 'right', 'LabelVerticalAlignment', 'bottom', 'HandleVisibility', 'off', 'FontSize', 8);
end
xlabel(ax, 'Function evaluations');  ylabel(ax, 'Best feasible combined MPG, SOC-corrected');
title(ax, 'Global optimization: best feasible design vs evaluations (ga: best penalized score per generation)');
legend(ax, 'Location', 'southeast');  xlim(ax, [0 max(arrayfun(@(r) max(r.hist(:, 1)), R))]);
exportgraphics(f, fullfile(resDir, 'opt_convergence.png'), 'Resolution', 150); close(f);

function [state, options, changed] = ga_log(options, state, flag)
% Record the best score after each generation.
persistent H
changed = false;
if ischar(flag) && strcmp(flag, 'reset'), H = []; return; end
if ischar(flag) && strcmp(flag, 'get'), state = H; return; end
H(end+1, :) = [state.FunEval, min(state.Score)];
end

function s = ctl_name(key)
if strcmp(key, 'th'), s = 'Thermostatic'; else, s = 'Load-following'; end
end

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
