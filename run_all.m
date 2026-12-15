function run_all()
% Run every project step in order.

root = fileparts(mfilename('fullpath'));
addpath(root, fullfile(root, 'models'), fullfile(root, 'scripts'));
scr = @(name) @() evalin('base', sprintf('run(''%s'');', fullfile(root, 'scripts', name)));
t0 = tic;

steps = {
    'Engine map import',            @() import_honda_map();
    'Road-load model build',        @() build_veh_roadload();
    'Road load (UDDS, HWFET)',      scr('run_road_load.m');
    'Traction motor sizing',        scr('size_motor.m');
    'Component maps',               scr('component_maps.m');
    'Simscape test circuits build', @() build_benches();
    'Simscape validation',          @() validate_components();
    'Genset model and best point',  scr('genset_analysis.m');
    'Thermostatic controller',      scr('run_thermostatic.m');
    'Controller comparison',        scr('run_controllers.m');
    'Baseline and energy flow',     scr('run_baseline.m');
    'Design-space grid sweep',      scr('run_sweep.m');
    'Global optimization',          scr('run_optimization.m');
    'Recommendation and highway penalty', scr('run_recommendation.m');
    'Paper figures',                @() paper_figures();
    'Figures folder',               @() collect_figures();
    };
for k = 1:size(steps, 1)
    fprintf('\n===== %d/%d  %s =====\n', k, size(steps, 1), steps{k, 1});
    t1 = tic;  steps{k, 2}();  close all;
    fprintf('----- %s done in %.0f s\n', steps{k, 1}, toc(t1));
end
fprintf('\nAll steps done in %.1f min. Results in %s\n', toc(t0) / 60, fullfile(root, 'results'));
end
