function build_veh_roadload()
%BUILD_VEH_ROADLOAD  Create models/veh_roadload.slx from the HW3 road-load model.
%
%   Copies hw/hw3/veh.slx (the HW3 file itself is never opened for writing) and
%   applies the fixes listed in TODO_TrackB.md, section D.1:
%     1. Road grade -2 deg (left over from HW3 Step 9) -> P.alpha_deg (= 0)
%     2. Fixed step 1 s -> P.dt (= 0.1 s, HW3 feedback); stop time -> P.t_end
%     3. Absolute-path From Spreadsheet -> From Workspace reading 'cyc'
%        (switchable UDDS/HWFET, linear interpolation between the 1 Hz points)
%     4. Hard-coded gains -> parameters from init_params.m (inertial force uses P.delta*P.m)
%     5. Logs v, a, F_trac, F_roll, F_aero, F_acc, F_grad and P_wheel
%        (the motor map needs torque and speed, not just power)
%   Re-running it rebuilds the model from scratch.

root = fileparts(fileparts(mfilename('fullpath')));            % final-project/
src  = fullfile(root, '..', 'hw', 'hw3', 'veh.slx');
mdl  = 'veh_roadload';
dst  = fullfile(root, 'models', [mdl '.slx']);

if bdIsLoaded(mdl), close_system(mdl, 0); end
if bdIsLoaded('veh'), close_system('veh', 0); end
copyfile(src, dst, 'f');
fileattrib(dst, '+w');
load_system(dst);

%% 1-2. Solver, step, stop time, auto-init
set_param(mdl, 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepDiscrete', ...
    'FixedStep', 'P.dt', 'StopTime', 'P.t_end', 'StartTime', '0', ...
    'ReturnWorkspaceOutputs', 'on');
set_param(mdl, 'InitFcn', sprintf([ ...
    'if ~exist(''P'',''var'') || ~exist(''cyc'',''var'')\n' ...
    '    run(fullfile(fileparts(get_param(''%s'',''FileName'')),''..'',''init_params.m''));\n' ...
    'end'], mdl));

%% 3. Drive cycle: From Spreadsheet (absolute path) -> From Workspace 'cyc'
old = [mdl '/From Spreadsheet'];
pos = get_param(old, 'Position');
lh  = get_param(old, 'LineHandles');
delete_line(lh.Outport);
delete_block(old);
add_block('simulink/Sources/From Workspace', [mdl '/Drive Cycle (mph)'], ...
    'Position', pos, 'VariableName', 'cyc', 'Interpolate', 'on', ...
    'OutputAfterFinalValue', 'Holding final value', 'SampleTime', 'P.dt');
add_line(mdl, 'Drive Cycle (mph)/1', 'Gain/1', 'autorouting', 'smart');
set_param([mdl '/Gain'], 'Gain', 'P.mph2ms');                       % mph -> m/s

%% 4. Parameters instead of hard-coded numbers (Vehicle Forces subsystem)
vf = [mdl '/Vehicle Forces'];
set_param([vf '/Constant1'], 'Value', 'P.alpha_deg');                % was -2 (!)
set_param([vf '/Gain'],  'Gain', '0.5*P.rho*P.Cd*P.A');              % was 0.4415
set_param([vf '/Gain1'], 'Gain', 'P.delta*P.m');                     % was 1500 (rotating-mass factor added)
set_param([vf '/Gain3'], 'Gain', 'P.Cr*P.m*P.g');                    % was 147.15
set_param([vf '/Gain4'], 'Gain', 'P.m*P.g');                         % was 14715

%% 5. Logging (timeseries, To Workspace)
logs = { ...  % block name      variable   source port
    'log_v',      'v',        'Gain/1'; ...                 % speed        [m/s]
    'log_a',      'a',        'Discrete Derivative/1'; ...  % acceleration [m/s^2]
    'log_Froll',  'F_roll',   'Vehicle Forces/1'; ...       % [N]
    'log_Faero',  'F_aero',   'Vehicle Forces/2'; ...       % [N]
    'log_Facc',   'F_acc',    'Vehicle Forces/3'; ...       % [N]
    'log_Ftrac',  'F_trac',   'Vehicle Forces/4'; ...       % [N]
    'log_Fgrad',  'F_grad',   'Vehicle Forces/5'; ...       % [N]
    'log_Pwheel', 'P_wheel',  'Product/1'};                 % [W]
x0 = 1500; y0 = 420;
for k = 1:size(logs, 1)
    add_block('simulink/Sinks/To Workspace', [mdl '/' logs{k,1}], ...
        'VariableName', logs{k,2}, 'SaveFormat', 'Timeseries', 'SampleTime', '-1', ...
        'Position', [x0, y0 + 45*(k-1), x0 + 90, y0 + 25 + 45*(k-1)]);
    add_line(mdl, logs{k,3}, [logs{k,1} '/1'], 'autorouting', 'smart');
end

%% Note on the canvas (for the model screenshot)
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
