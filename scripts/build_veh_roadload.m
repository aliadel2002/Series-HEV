function build_veh_roadload()
% Build models/veh_roadload.slx from the HW3 road-load model.

root = fileparts(fileparts(mfilename('fullpath')));
src  = fullfile(root, 'data', 'inputs', 'hw3_veh.slx');
mdl  = 'veh_roadload';
dst  = fullfile(root, 'models', [mdl '.slx']);

if bdIsLoaded(mdl), close_system(mdl, 0); end
if bdIsLoaded('veh'), close_system('veh', 0); end
copyfile(src, dst, 'f');
fileattrib(dst, '+w');
load_system(dst);

% Solver, step, stop time, auto-init
set_param(mdl, 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepDiscrete', ...
    'FixedStep', 'P.dt', 'StopTime', 'P.t_end', 'StartTime', '0', ...
    'ReturnWorkspaceOutputs', 'on');
set_param(mdl, 'InitFcn', sprintf([ ...
    'if ~exist(''P'',''var'') || ~exist(''cyc'',''var'')\n' ...
    '    run(fullfile(fileparts(get_param(''%s'',''FileName'')),''..'',''init_params.m''));\n' ...
    'end'], mdl));

% Drive cycle: From Spreadsheet -> From Workspace 'cyc'
old = [mdl '/From Spreadsheet'];
pos = get_param(old, 'Position');
lh  = get_param(old, 'LineHandles');
delete_line(lh.Outport);
delete_block(old);
add_block('simulink/Sources/From Workspace', [mdl '/Drive Cycle (mph)'], ...
    'Position', pos, 'VariableName', 'cyc', 'Interpolate', 'on', ...
    'OutputAfterFinalValue', 'Holding final value', 'SampleTime', 'P.dt');
add_line(mdl, 'Drive Cycle (mph)/1', 'Gain/1', 'autorouting', 'smart');
set_param([mdl '/Gain'], 'Gain', 'P.mph2ms');

% Parameters instead of hard-coded numbers
vf = [mdl '/Vehicle Forces'];
set_param([vf '/Constant1'], 'Value', 'P.alpha_deg');
set_param([vf '/Gain'],  'Gain', '0.5*P.rho*P.Cd*P.A');
set_param([vf '/Gain1'], 'Gain', 'P.delta*P.m');
set_param([vf '/Gain3'], 'Gain', 'P.Cr*P.m*P.g');
set_param([vf '/Gain4'], 'Gain', 'P.m*P.g');

% Logging
logs = { ...
    'log_v',      'v',        'Gain/1'; ...
    'log_a',      'a',        'Discrete Derivative/1'; ...
    'log_Froll',  'F_roll',   'Vehicle Forces/1'; ...
    'log_Faero',  'F_aero',   'Vehicle Forces/2'; ...
    'log_Facc',   'F_acc',    'Vehicle Forces/3'; ...
    'log_Ftrac',  'F_trac',   'Vehicle Forces/4'; ...
    'log_Fgrad',  'F_grad',   'Vehicle Forces/5'; ...
    'log_Pwheel', 'P_wheel',  'Product/1'};
x0 = 1500; y0 = 420;
for k = 1:size(logs, 1)
    add_block('simulink/Sinks/To Workspace', [mdl '/' logs{k,1}], ...
        'VariableName', logs{k,2}, 'SaveFormat', 'Timeseries', 'SampleTime', '-1', ...
        'Position', [x0, y0 + 45*(k-1), x0 + 90, y0 + 25 + 45*(k-1)]);
    add_line(mdl, logs{k,3}, [logs{k,1} '/1'], 'autorouting', 'smart');
end

% Note on the canvas
try
    note = Simulink.Annotation([mdl '/Derived from HW3 veh.slx: grade = P.alpha_deg (0), step = P.dt, ' ...
        'cycle from workspace variable cyc, all constants from init_params.m']);
    note.Position = [40 20 900 40];
catch
end

save_system(mdl, dst);
close_system(mdl, 0);
fprintf('Built %s\n', dst);
end
