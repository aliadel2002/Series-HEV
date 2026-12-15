% Plots of the design sweep.

root = fileparts(fileparts(mfilename('fullpath')));
resDir = fullfile(root, 'results');
load(fullfile(resDir, 'sweep_results.mat'), 'T', 'gv', 'nom', 'vars', 'sz', 'best', 'Tc', 'cg', 'nth', 'nomctl');
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end

% MPG vs each variable, infeasible region shaded
cols = struct('th', [0.85 0.2 0.1], 'lf', [0.1 0.35 0.85]);
labels = struct('Pm', 'Motor peak power [kW]', 'Pg', 'Genset DC rating [kW]', ...
                'Eb', 'Battery energy [kWh] (292 cells x N_p strings)', 'G', 'Final-drive ratio G [-]');
f = figure('Visible', 'off', 'Position', [100 100 1150 800]); setLight(f);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for k = 1:4
    ax = nexttile; hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
    idx = slice_index(vars{k}, vars, gv, nom, sz);
    x = gv.(vars{k});
    st = T(idx, :);
    bad = ~(st.ok_accel & st.ok_top & st.ok_grade);
    mc = [st.th_mpg_comb; st.lf_mpg_comb];  yl = [floor(min(mc) / 2) * 2 - 2, ceil(max(mc) / 2) * 2 + 3];
    shade_spans(ax, x, bad, yl, st);
    for s = {'th', 'lf'}
        y = st.([s{1} '_mpg_comb']);  ok = st.([s{1} '_feasible']);
        plot(ax, x, y, '-', 'Color', cols.(s{1}), 'LineWidth', 1.4, 'DisplayName', names_ctl(s{1}));
        plot(ax, x(ok), y(ok), 'o', 'Color', cols.(s{1}), 'MarkerFaceColor', cols.(s{1}), 'MarkerSize', 6, 'HandleVisibility', 'off');
        plot(ax, x(~ok), y(~ok), 'o', 'Color', cols.(s{1}), 'MarkerFaceColor', 'w', 'MarkerSize', 6, 'HandleVisibility', 'off');
    end
    xline(ax, nom.(vars{k}), 'k:', 'nominal', 'LabelVerticalAlignment', 'bottom', 'HandleVisibility', 'off');
    ylim(ax, yl);  xlim(ax, [x(1) x(end)] + [-0.5 0.5] * min(diff(x)));
    xlabel(ax, labels.(vars{k}));  ylabel(ax, 'Combined MPG, SOC-corrected');
    if k == 1
        plot(ax, nan, nan, 'ko', 'MarkerFaceColor', 'k', 'DisplayName', 'feasible');
        plot(ax, nan, nan, 'ko', 'MarkerFaceColor', 'w', 'DisplayName', 'infeasible');
        patch(ax, nan, nan, [0.85 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'fails a performance target');
        legend(ax, 'Location', 'northeast');
    end
end
title(tl, sprintf('Combined fuel economy vs one design variable (others at nominal: %g kW motor, %g kW genset, %.2f kWh, G = %g)', ...
    nom.Pm, nom.Pg, nom.Eb, nom.G));
exportgraphics(f, fullfile(resDir, 'sweep_1d.png'), 'Resolution', 150); close(f);

% 2-D maps, infeasible cells greyed
f = figure('Visible', 'off', 'Position', [100 100 1250 900]); setLight(f);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
pairs = {{'Pg', 'Eb'}, {'Pm', 'G'}};
allmc = [T.th_mpg_comb; T.lf_mpg_comb];
for p = 1:2
    for s = {'th', 'lf'}
        ax = nexttile; map_tile(ax, pairs{p}{1}, pairs{p}{2}, s{1}, T, gv, nom, vars, sz, labels, best.(s{1}));
        title(ax, sprintf('%s: %s x %s', names_ctl(s{1}), strtok(labels.(pairs{p}{1}), '['), strtok(labels.(pairs{p}{2}), '[')));
    end
end
cb = colorbar; cb.Layout.Tile = 'east'; cb.Label.String = 'Combined MPG, SOC-corrected';
set(findobj(f, 'Type', 'axes'), 'CLim', [floor(prctile(allmc, 2)), ceil(max(allmc))]);
arrayfun(@text_contrast, findobj(f, 'Type', 'axes'));
title(tl, 'Grid maps (other two variables at nominal). Grey = infeasible, star = nominal, square = best feasible in the whole grid if it lies on this slice');
exportgraphics(f, fullfile(resDir, 'sweep_maps.png'), 'Resolution', 150); close(f);

% Controller parameters at the nominal hardware
f = figure('Visible', 'off', 'Position', [100 100 1150 450]); setLight(f);
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
Mth = reshape(Tc.mpg_comb_corr(1:nth), numel(cg.P_on), numel(cg.band));  Fth = reshape(Tc.feasible(1:nth), size(Mth));
Mlf = reshape(Tc.mpg_comb_corr(nth+1:end), numel(cg.K_soc), numel(cg.tau));  Flf = reshape(Tc.feasible(nth+1:end), size(Mlf));
ax = nexttile; heat(ax, cg.P_on, cg.band, Mth, Fth);
xlabel(ax, 'Genset power when on, P_{on} [kW]'); ylabel(ax, 'SOC half-band around 60 % [%]');
title(ax, sprintf('Thermostatic (nominal: %.1f kW, \\pm%g %%)', nomctl.P_on_kW, nomctl.half_band_pct));
clim(ax, [max(floor(min(Mth(Fth))) - 0.5, ceil(max(Mth(Fth))) - 8), ceil(max(Mth(Fth)))]);
cb = colorbar(ax);  cb.Label.String = 'Combined MPG, SOC-corrected';  text_contrast(ax);
ax = nexttile; heat(ax, cg.K_soc, cg.tau, Mlf, Flf);
xlabel(ax, 'SOC gain K_{soc} [kW per unit SOC]'); ylabel(ax, 'Demand averaging time \tau [s]');
title(ax, sprintf('Load-following (nominal: %g kW, %g s)', nomctl.K_soc_kW, nomctl.tau_s));
clim(ax, [min(Mlf(:)) - 0.2, max(Mlf(:)) + 0.05]);
cb = colorbar(ax);  cb.Label.String = 'Combined MPG, SOC-corrected';  text_contrast(ax);
title(tl, 'Controller parameters at the nominal hardware (grey = not charge sustaining or a limit exceeded)');
exportgraphics(f, fullfile(resDir, 'sweep_controller.png'), 'Resolution', 150); close(f);

function s = names_ctl(key)
if strcmp(key, 'th'), s = 'Thermostatic'; else, s = 'Load-following'; end
end

function idx = slice_index(var, vars, gv, nom, sz)
% Grid indices along one variable, the others at nominal.
sub = cellfun(@(f) find(gv.(f) == nom.(f)), vars, 'UniformOutput', false);
k = find(strcmp(vars, var));  n = numel(gv.(var));  idx = zeros(n, 1);
for j = 1:n, sub{k} = j; idx(j) = sub2ind(sz, sub{:}); end
end

function shade_spans(ax, x, bad, yl, st)
% Shade the infeasible ranges.
e = [x(1) - (x(2) - x(1)) / 2, (x(1:end-1) + x(2:end)) / 2, x(end) + (x(end) - x(end-1)) / 2];
k = 1;
while k <= numel(x)
    if ~bad(k), k = k + 1; continue; end
    j = k;  while j < numel(x) && bad(j + 1), j = j + 1; end
    patch(ax, [e(k) e(j+1) e(j+1) e(k)], [yl(1) yl(1) yl(2) yl(2)], [0.85 0.85 0.85], ...
        'EdgeColor', 'none', 'FaceAlpha', 0.7, 'HandleVisibility', 'off');
    why = {};
    if any(~st.ok_accel(k:j)), why{end+1} = '0-60 > 9 s'; end
    if any(~st.ok_top(k:j)),   why{end+1} = '130 km/h'; end
    if any(~st.ok_grade(k:j)), why{end+1} = sprintf('5%s grade', char(176)); end
    text(ax, (e(k) + e(j+1)) / 2, yl(2) - 0.04 * diff(yl), strjoin(why, newline), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', 'FontSize', 8, 'Color', [0.3 0.3 0.3]);
    k = j + 1;
end
end

function map_tile(ax, vx, vy, s, T, gv, nom, vars, sz, labels, ibest)
% MPG map over two variables.
x = gv.(vx);  y = gv.(vy);  M = nan(numel(y), numel(x));  F = false(size(M));
sub = cellfun(@(f) find(gv.(f) == nom.(f)), vars, 'UniformOutput', false);
kx = find(strcmp(vars, vx));  ky = find(strcmp(vars, vy));
for i = 1:numel(x)
    for j = 1:numel(y)
        sub{kx} = i;  sub{ky} = j;  r = sub2ind(sz, sub{:});
        M(j, i) = T.([s '_mpg_comb'])(r);  F(j, i) = T.([s '_feasible'])(r);
    end
end
heat(ax, x, y, M', F');
plot(ax, find(x == nom.(vx)) - 0.33, find(y == nom.(vy)) + 0.3, 'kp', 'MarkerSize', 11, 'MarkerFaceColor', 'w', 'LineWidth', 1);
bsub = cell(1, 4);  [bsub{:}] = ind2sub(sz, ibest);
others = setdiff(1:4, [kx ky]);
if all(arrayfun(@(o) gv.(vars{o})(bsub{o}) == nom.(vars{o}), others))
    rectangle(ax, 'Position', [bsub{kx} - 0.5, bsub{ky} - 0.5, 1, 1], 'EdgeColor', 'k', 'LineWidth', 2.5);
end
xlabel(ax, labels.(vx));  ylabel(ax, labels.(vy));
end

function heat(ax, x, y, M, F)
% Cell map with infeasible cells in grey.
hold(ax, 'on');
imagesc(ax, 1:numel(x), 1:numel(y), M');
G = double(~F');  G(G == 0) = NaN;
image(ax, 1:numel(x), 1:numel(y), repmat(reshape([0.82 0.82 0.82], 1, 1, 3), numel(y), numel(x)), ...
    'AlphaData', double(~isnan(G)));
for i = 1:numel(x)
    for j = 1:numel(y)
        c = 'k';  if ~F(i, j), c = [0.35 0.35 0.35]; end
        text(ax, i, j, sprintf('%.1f', M(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 7.5, 'Color', c);
    end
end
colormap(ax, parula);  axis(ax, 'tight');  ax.YDir = 'normal';
set(ax, 'XTick', 1:numel(x), 'XTickLabel', compose('%.3g', x), 'YTick', 1:numel(y), 'YTickLabel', compose('%.3g', y));
box(ax, 'on');
end

function text_contrast(ax)
% Cell text color for contrast.
cl = ax.CLim;  cm = colormap(ax);
for h = findobj(ax, 'Type', 'text')'
    if ~isequal(h.Color, [0 0 0]), continue; end
    v = (str2double(h.String) - cl(1)) / diff(cl);
    c = cm(max(1, min(size(cm, 1), round(v * (size(cm, 1) - 1)) + 1)), :);
    if 0.299 * c(1) + 0.587 * c(2) + 0.114 * c(3) < 0.5, h.Color = [1 1 1]; end
end
end

function setLight(f)
try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end
end
