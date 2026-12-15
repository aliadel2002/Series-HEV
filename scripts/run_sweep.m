% Grid sweep over motor, genset, battery and final drive ratio.

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
resDir = fullfile(root, 'results');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
W = struct();
W.UDDS  = load(fullfile(resDir, 'wheel_demand_UDDS.mat'));
W.HWFET = load(fullfile(resDir, 'wheel_demand_HWFET.mat'));
P.sweep = struct('dSOC_max', 0.05, 'grade_genset_only', true);
ratio_cont = P.mot.P_cont / P.mot.P_pk;

% Grid
gv = struct();
gv.Pm = [70 75 80 85 90 100 110 120 130];
gv.Pg = [30 40 50 55 60 65 70 75 80];
gv.Np = 1:5;
gv.G  = [6 6.5 7 7.5 8 8.5];
if exist('sweep_quick', 'var') && sweep_quick
    gv = struct('Pm', [70 85 100], 'Pg', [30 60 80], 'Np', [1 2 4], 'G', [7 8 8.5]);
end
gv.Eb = arrayfun(@(n) make_battery([], P.bat.cell, n).E_kWh, gv.Np);
nom   = struct('Pm', P.mot.P_pk/1e3, 'Pg', P.gs.P_dc_rated/1e3, 'Eb', P.bat.E_kWh, 'G', P.G);
vars  = {'Pm', 'Pg', 'Eb', 'G'};
sz    = cellfun(@(f) numel(gv.(f)), vars);
N     = prod(sz);
GSc   = arrayfun(@(p) make_genset(p * 1e3, P), gv.Pg, 'UniformOutput', false);

nw = 0;
try
    pool = gcp('nocreate');
    if isempty(pool), pool = parpool('Processes', min(8, feature('numcores'))); end
    nw = pool.NumWorkers;
catch
    fprintf('No parallel pool; running serially.\n');
end
fprintf('Sweep: %d designs x 2 controllers x 2 cycles on %d workers\n', N, nw);
t0 = tic;
out = cell(N, 1);
parfor (i = 1:N, nw)
    [a, b, c, d] = ind2sub(sz, i);
    Q = P;
    Q.mot = make_machine('Traction motor', gv.Pm(a) * 1e3, ratio_cont * gv.Pm(a) * 1e3, P.mot.n_max, P.mot.x);
    Q.gs  = GSc{b};  Q.gen = GSc{b}.gen;
    Q.bat = make_battery([], P.bat.cell, gv.Np(c));
    Q.G   = gv.G(d);
    Q.ctl.th.P_on  = GSc{b}.best.P_dc;
    Q.ctl.lf.P_max = GSc{b}.P_dc_rated;
    out{i} = evaluate_design(Q, W);
end
fprintf('Grid done in %.1f min\n', toc(t0) / 60);
S = [out{:}];

% Tables
[A, B, C, Dd] = ndgrid(1:sz(1), 1:sz(2), 1:sz(3), 1:sz(4));
T = table(gv.Pm(A(:))', gv.Pg(B(:))', gv.Eb(C(:))', gv.Np(C(:))', gv.G(Dd(:))', ...
    [S.t60]', [S.v_max_kmh]', [S.P_dc_top]'/1e3, [S.P_dc_grade]'/1e3, [S.P_dc_avail]'/1e3, ...
    [S.ok_acc]', [S.ok_top]', [S.ok_grade]', ...
    'VariableNames', {'P_mot_kW', 'P_gs_kW', 'E_bat_kWh', 'N_p', 'G', 't0_60_s', 'v_max_kmh', ...
    'P_dc_130kmh_kW', 'P_dc_grade_kW', 'P_dc_avail_kW', 'ok_accel', 'ok_top', 'ok_grade'});
for s = {'th', 'lf'}
    X = [S.(s{1})];
    T.([s{1} '_mpg_UDDS'])      = [X.mpg_c_u]';
    T.([s{1} '_mpg_HWFET'])     = [X.mpg_c_h]';
    T.([s{1} '_mpg_comb'])      = [X.mpg_c]';
    T.([s{1} '_mpg_comb_raw'])  = [X.mpg]';
    T.([s{1} '_dSOC_UDDS_pct']) = 100 * [X.dSOC_u]';
    T.([s{1} '_dSOC_HWFET_pct'])= 100 * [X.dSOC_h]';
    T.([s{1} '_SOC_min_pct'])   = 100 * [X.SOC_min]';
    T.([s{1} '_unmet_s'])       = [X.unmet_s]';
    T.([s{1} '_ok_cycle'])      = [X.ok_cycle]';
    T.([s{1} '_ok_cs'])         = [X.ok_cs]';
    T.([s{1} '_feasible'])      = [X.ok]';
end
writetable(T, fullfile(resDir, 'sweep_grid.csv'));

inom = sub2ind(sz, find(gv.Pm == nom.Pm), find(gv.Pg == nom.Pg), find(gv.Eb == nom.Eb), find(gv.G == nom.G));
rows = {};  best = struct();
for s = {'th', 'lf'}
    mc = T.([s{1} '_mpg_comb']);  ok = T.([s{1} '_feasible']);
    m = mc;  m(~ok) = -Inf;  [~, ib] = max(m);  best.(s{1}) = ib;
    for r = [inom, ib]
        tag = 'nominal';  if r == ib, tag = 'best feasible'; end
        rows(end+1, :) = {names_ctl(s{1}), tag, T.P_mot_kW(r), T.P_gs_kW(r), T.E_bat_kWh(r), T.G(r), ...
            T.t0_60_s(r), T.([s{1} '_mpg_UDDS'])(r), T.([s{1} '_mpg_HWFET'])(r), mc(r), ...
            T.([s{1} '_mpg_comb_raw'])(r), ok(r), sum(ok)};
    end
end
Sm = cell2table(rows, 'VariableNames', {'controller', 'design', 'P_mot_kW', 'P_gs_kW', 'E_bat_kWh', 'G', ...
    't0_60_s', 'mpg_UDDS_corr', 'mpg_HWFET_corr', 'mpg_comb_corr', 'mpg_comb_raw', 'feasible', 'n_feasible_in_grid'});
writetable(Sm, fullfile(resDir, 'sweep_summary.csv'));  disp(Sm);
fprintf('Feasible designs: thermostatic %d, load-following %d of %d\n', sum(T.th_feasible), sum(T.lf_feasible), N);
fprintf('Failing: accel %d, 130 km/h %d, grade %d (static, of %d)\n', sum(~T.ok_accel), sum(~T.ok_top), sum(~T.ok_grade), N);

% Controller-parameter sweep at the nominal hardware
cg = struct();
cg.P_on  = [10 12 15 18 21 24 28 32 40];
cg.band  = [2.5 5 7.5 10];
cg.K_soc = [50 100 150 250 400];
cg.tau   = [10 20 30 60 120];
nth = numel(cg.P_on) * numel(cg.band);  nlf = numel(cg.K_soc) * numel(cg.tau);
cout = cell(nth + nlf, 1);
parfor (i = 1:nth + nlf, nw)
    Q = P;
    if i <= nth
        [a, b] = ind2sub([numel(cg.P_on), numel(cg.band)], i);
        c = Q.ctl.th;  c.P_on = cg.P_on(a) * 1e3;
        c.SOC_on = Q.ctl.SOC0 - cg.band(b) / 100;  c.SOC_off = Q.ctl.SOC0 + cg.band(b) / 100;
        cout{i} = evaluate_design(Q, W, struct('th', c));
    else
        [a, b] = ind2sub([numel(cg.K_soc), numel(cg.tau)], i - nth);
        c = Q.ctl.lf;  c.K_soc = cg.K_soc(a) * 1e3;  c.tau_avg = cg.tau(b);
        cout{i} = evaluate_design(Q, W, struct('lf', c));
    end
end
crow = cell(nth + nlf, 9);
for i = 1:nth + nlf
    if i <= nth
        [a, b] = ind2sub([numel(cg.P_on), numel(cg.band)], i);  X = cout{i}.th;
        crow(i, 1:3) = {'Thermostatic', sprintf('P_on = %g kW', cg.P_on(a)), sprintf('SOC %g-%g %%', 60 - cg.band(b), 60 + cg.band(b))};
    else
        [a, b] = ind2sub([numel(cg.K_soc), numel(cg.tau)], i - nth);  X = cout{i}.lf;
        crow(i, 1:3) = {'Load-following', sprintf('K_soc = %g kW', cg.K_soc(a)), sprintf('tau = %g s', cg.tau(b))};
    end
    crow(i, 4:9) = {X.mpg_c_u, X.mpg_c_h, X.mpg_c, X.starts_u, 100 * max(abs([X.dSOC_u X.dSOC_h])), X.ok};
end
Tc = cell2table(crow, 'VariableNames', {'controller', 'param1', 'param2', 'mpg_UDDS_corr', ...
    'mpg_HWFET_corr', 'mpg_comb_corr', 'starts_UDDS', 'max_abs_dSOC_pct', 'feasible'});
writetable(Tc, fullfile(resDir, 'sweep_controller.csv'));
nomctl = struct('P_on_kW', P.ctl.th.P_on / 1e3, 'half_band_pct', 100 * (P.ctl.th.SOC_off - P.ctl.th.SOC_on) / 2, ...
    'K_soc_kW', P.ctl.lf.K_soc / 1e3, 'tau_s', P.ctl.lf.tau_avg);
save(fullfile(resDir, 'sweep_results.mat'), 'T', 'S', 'gv', 'nom', 'vars', 'sz', 'best', 'Sm', 'Tc', 'cg', 'nth', 'cout', 'nomctl');

run(fullfile(root, 'scripts', 'plot_sweep.m'));

function s = names_ctl(key)
if strcmp(key, 'th'), s = 'Thermostatic'; else, s = 'Load-following'; end
end
