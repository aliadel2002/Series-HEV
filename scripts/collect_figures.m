function collect_figures()
% Copy all plots into figures/, one folder per step.

root = fileparts(fileparts(mfilename('fullpath')));
dst  = fullfile(root, 'figures');
groups = {
    '01_road_load',            'results',   {'road_load_*.png'}
    '02_motor_sizing',         'results',   {'motor_*.png'}
    '03_component_models',     'results',   {'comp_*.png'}
    '03_simscape_validation',  'results',   {'val_*.png'}
    '04_genset',               'results',   {'genset_*.png'}
    '05_06_controllers',       'results',   {'thermo_*.png', 'ctl_*.png'}
    '07_baseline',             'results',   {'baseline_*.png'}
    '08_grid_sweep',           'results',   {'sweep_*.png'}
    '09_optimization',         'results',   {'opt_*.png'}
    '10_recommendation',       'results',   {'rec_*.png', 'highway_*.png'}
    'models_screenshots',      'results',   {'model_*.png'}
    'models_annotated',        'annotated', {'*.png'}
    };
n = 0;
for g = 1:size(groups, 1)
    out = fullfile(dst, groups{g, 1});  if ~isfolder(out), mkdir(out); end
    for p = groups{g, 3}
        f = dir(fullfile(root, groups{g, 2}, p{1}));
        for k = 1:numel(f)
            copyfile(fullfile(f(k).folder, f(k).name), fullfile(out, f(k).name));  n = n + 1;
        end
    end
end
fprintf('Copied %d figures into %s\n', n, dst);
end
