function build_benches()
%BUILD_BENCHES  Build the Simscape Electrical test circuits that validate each component model.
%
%   models/bench_battery.slx    Battery (Table-Based) + controlled current source
%   models/bench_rectifier.slx  three-phase EMF + R-L + diode bridge (Rectifier (Three-Phase)) + DC bus
%   models/bench_inverter.slx   DC bus + two-level IGBT bridge (Converter (Three-Phase)), sine-triangle
%                               PWM at 10 kHz, three-phase R-L load
%   models/bench_pmsm.slx       PMSM fed by three-phase voltage sources, shaft held at constant speed
%
%   Block parameters refer to the structs BT, RC, IV, PM; scripts/validate_components.m sets
%   them per test point and runs the circuits. Re-running this rebuilds the models.

root = fileparts(fileparts(mfilename('fullpath')));
load_system('fl_lib'); load_system('ee_lib'); load_system('nesl_utility'); load_system('simulink');
build_battery(root); build_rectifier(root); build_inverter(root); build_pmsm(root);
end

%% ======================================================================
function build_battery(root)
mdl = new_model('bench_battery');
B   = addb(mdl, sprintf('ee_lib/Sources/Battery\n(Table-Based)'), 'Battery', [300 150 340 210]);
set_param(B, 'T_dependence', 'simscape.enum.tablebattery.temperature_dependence.no', ...
    'SOC_vec', 'BT.SOC_bp', 'V0_vec', 'BT.OCV_tb', 'prm_dir', 'simscape.enum.tablebattery.prm_dir.currentDirectionality', ...
    'R0_dis_vec', 'BT.R_dis*ones(size(BT.SOC_bp))', 'R0_ch_vec', 'BT.R_ch*ones(size(BT.SOC_bp))', ...
    'AH', 'BT.Q_Ah', 'SOC_port', 'simscape.enum.tablebattery.enable.yes', ...
    'stateOfCharge_specify', 'on', 'stateOfCharge_priority', 'High', 'stateOfCharge', 'BT.SOC0');
CS  = addb(mdl, 'fl_lib/Electrical/Electrical Sources/Controlled Current Source', 'Load current', [500 150 540 210]);
VS  = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Voltage Sensor', 'Terminal voltage', [400 260 440 320]);
GND = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Electrical Reference', 'Ref', [310 380 330 400]);
SC  = addb(mdl, 'nesl_utility/Solver Configuration', 'Solver', [150 360 200 390]);
set_param(SC, 'UseLocalSolver', 'on', 'LocalSolverChoice', 'NE_BACKWARD_EULER_ADVANCER', 'LocalSolverSampleTime', 'BT.dt');
% battery + : load tail and sensor +; battery - : load head, sensor -, reference
pc(mdl, B, 'L', 1, CS, 'R', 2);  pc(mdl, B, 'L', 1, VS, 'L', 1);
pc(mdl, B, 'R', 1, CS, 'L', 1);  pc(mdl, B, 'R', 1, VS, 'R', 2);
pc(mdl, B, 'R', 1, GND, 'L', 1); pc(mdl, SC, 'R', 1, GND, 'L', 1);
% current command (A, + = discharge)
FW = addb(mdl, 'simulink/Sources/From Workspace', 'I profile', [560 40 640 70]);
set_param(FW, 'VariableName', 'BT.Iprof', 'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value');
SP = addb(mdl, 'nesl_utility/Simulink-PS Converter', 'S-PS I', [680 45 710 65]);
set_param(SP, 'Unit', 'A', 'FilteringAndDerivatives', 'zero');
add_line(mdl, 'I profile/1', 'S-PS I/1');
pc(mdl, SP, 'R', 1, CS, 'R', 1);
% outputs: terminal voltage, SOC, current command
ps_out(mdl, VS, 'R', 1, 'V', 'Vt', [520 280]);
ps_out(mdl, B,  'L', 2, '1', 'SOC', [520 340]);
TW = addb(mdl, 'simulink/Sinks/To Workspace', 'log_I', [760 100 830 120]);
set_param(TW, 'VariableName', 'I', 'SaveFormat', 'Timeseries');
add_line(mdl, 'I profile/1', 'log_I/1', 'autorouting', 'smart');
set_param(mdl, 'StopTime', 'BT.t_end', 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepAuto', ...
    'FixedStep', 'BT.dt', 'ReturnWorkspaceOutputs', 'on');
finish(mdl, root, 'Battery test circuit: HW8-type pack (Battery (Table-Based), OCV(SOC) table, R_0) driven by a current profile');
end

%% ======================================================================
function build_rectifier(root)
mdl = new_model('bench_rectifier');
N   = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Electrical Reference', 'Neutral', [120 470 140 490]);
SC  = addb(mdl, 'nesl_utility/Solver Configuration', 'Solver', [20 430 70 460]);
set_param(SC, 'UseLocalSolver', 'on', 'LocalSolverChoice', 'NE_BACKWARD_EULER_ADVANCER', 'LocalSolverSampleTime', 'RC.dt');
pc(mdl, SC, 'R', 1, N, 'L', 1);
RB  = addb(mdl, sprintf('ee_lib/Semiconductors &\nConverters/Converters/Rectifier\n(Three-Phase)'), 'Diode bridge', [620 150 700 250]);
set_param(RB, 'port_option', 'ee.enum.threePhasePort.expanded', 'Vf', 'RC.V_F', 'Ron', 'RC.Ron', 'Goff', '1e-6');
ph = 'abc';  shifts = {'RC.shift', 'RC.shift-120', 'RC.shift+120'};
Isens = zeros(1,3);  Vsens = zeros(1,3);
for k = 1:3
    y = 60 + 120*(k-1);
    E  = addb(mdl, 'fl_lib/Electrical/Electrical Sources/AC Voltage Source', ['EMF ' ph(k)], [100 y 140 y+50]);
    set_param(E, 'amp', 'RC.amp', 'shift', shifts{k}, 'frequency', 'RC.f');
    R  = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Resistor', ['Rs ' ph(k)], [200 y 240 y+30]);   set_param(R, 'R', 'RC.Rs');
    L  = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Inductor', ['Ls ' ph(k)], [280 y 320 y+30]);   set_param(L, 'l', 'RC.Ls');
    CI = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Current Sensor', ['I ' ph(k)], [380 y 420 y+40]);
    VV = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ['V ' ph(k)], [480 y+40 520 y+100]);
    pc(mdl, E, 'L', 1, R, 'L', 1);  pc(mdl, R, 'R', 1, L, 'L', 1);  pc(mdl, L, 'R', 1, CI, 'L', 1);
    pc(mdl, CI, 'R', 2, RB, 'L', k); pc(mdl, CI, 'R', 2, VV, 'L', 1);
    pc(mdl, E, 'R', 1, N, 'L', 1);   pc(mdl, VV, 'R', 2, N, 'L', 1);
    Isens(k) = CI;  Vsens(k) = VV;
end
CD  = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Current Sensor', 'I dc', [780 140 820 180]);
VB  = addb(mdl, 'fl_lib/Electrical/Electrical Sources/DC Voltage Source', 'DC bus (battery)', [880 180 920 240]);
set_param(VB, 'v0', 'RC.Vdc');
pc(mdl, RB, 'R', 1, CD, 'L', 1);  pc(mdl, CD, 'R', 2, VB, 'L', 1);  pc(mdl, VB, 'R', 1, RB, 'R', 2);
sig = {Isens(1),'R',1,'A'; Isens(2),'R',1,'A'; Isens(3),'R',1,'A'; Vsens(1),'R',1,'V'; Vsens(2),'R',1,'V'; Vsens(3),'R',1,'V'; CD,'R',1,'A'};
mux_out(mdl, sig, 'Y', [1000 300]);    % Y = [ia ib ic va vb vc Idc]
set_param(mdl, 'StopTime', 'RC.t_end', 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepAuto', ...
    'FixedStep', 'RC.dt', 'ReturnWorkspaceOutputs', 'on');
finish(mdl, root, 'Rectifier test circuit: generator EMF + R-L, three-phase diode bridge (V_F, R_on), DC bus at battery voltage');
end

%% ======================================================================
function build_inverter(root)
mdl = new_model('bench_inverter');
VB  = addb(mdl, 'fl_lib/Electrical/Electrical Sources/DC Voltage Source', 'DC bus (battery)', [60 200 100 260]);
set_param(VB, 'v0', 'IV.Vdc');
GND = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Electrical Reference', 'Ref', [70 330 90 350]);
SC  = addb(mdl, 'nesl_utility/Solver Configuration', 'Solver', [-60 300 -10 330]);
set_param(SC, 'UseLocalSolver', 'on', 'LocalSolverChoice', 'NE_BACKWARD_EULER_ADVANCER', 'LocalSolverSampleTime', 'IV.dt');
CD  = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Current Sensor', 'I dc', [160 150 200 190]);
CV  = addb(mdl, sprintf('ee_lib/Semiconductors &\nConverters/Converters/Converter\n(Three-Phase)'), 'IGBT bridge', [300 160 380 240]);
set_param(CV, 'port_option', 'ee.enum.threePhasePort.expanded', ...
    'fidelity_option', 'ee.enum.converters.fidelity.detailed', 'device_type', 'ee.enum.converters.switchingdevice.igbt', ...
    'Vth', '6', 'Vf', 'IV.V_on', 'Ron', 'IV.Ron', 'Goff', '1e-6', ...
    'diode_param', 'ee.enum.converters.protectiondiode.nodynamics', 'diode_Vf', 'IV.V_on', 'diode_Ron', 'IV.Ron', 'diode_Goff', '1e-6');
pc(mdl, VB, 'L', 1, CD, 'L', 1);  pc(mdl, CD, 'R', 2, CV, 'R', 1);
pc(mdl, CV, 'R', 2, VB, 'R', 1);  pc(mdl, VB, 'R', 1, GND, 'L', 1);  pc(mdl, SC, 'R', 1, GND, 'L', 1);
% three-phase wye R-L load
ph = 'abc';  Isens = zeros(1,3);  Rl = zeros(1,3);  Ll = zeros(1,3);
for k = 1:3
    y = 80 + 110*(k-1);
    CI = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Current Sensor', ['I ' ph(k)], [480 y 520 y+40]);
    Rl(k) = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Resistor', ['R load ' ph(k)], [580 y 620 y+30]);  set_param(Rl(k), 'R', 'IV.R');
    Ll(k) = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Inductor', ['L load ' ph(k)], [660 y 700 y+30]); set_param(Ll(k), 'l', 'IV.L');
    pc(mdl, CV, 'L', k+1, CI, 'L', 1);  pc(mdl, CI, 'R', 2, Rl(k), 'L', 1);  pc(mdl, Rl(k), 'R', 1, Ll(k), 'L', 1);
    Isens(k) = CI;
end
pc(mdl, Ll(1), 'R', 1, Ll(2), 'R', 1);  pc(mdl, Ll(1), 'R', 1, Ll(3), 'R', 1);   % load neutral
% sine-triangle PWM: upper switch on when reference > carrier, lower switch complementary
CR = addb(mdl, 'simulink/Sources/Repeating Sequence', 'Carrier', [-260 620 -220 650]);
set_param(CR, 'rep_seq_t', '[0 0.5 1]/IV.f_sw', 'rep_seq_y', '[-1 1 -1]');
gates = {};
for k = 1:3
    y = 420 + 60*(k-1);
    SW = addb(mdl, 'simulink/Sources/Sine Wave', ['Ref ' ph(k)], [-260 y -220 y+30]);
    set_param(SW, 'Amplitude', 'IV.m', 'Frequency', '2*pi*IV.f', 'Phase', sprintf('pi/2 - %d*2*pi/3', k-1), 'SampleTime', '0');
    RO = addb(mdl, 'simulink/Logic and Bit Operations/Relational Operator', ['Cmp ' ph(k)], [-160 y -130 y+30]);
    set_param(RO, 'Operator', '>');
    NO = addb(mdl, 'simulink/Logic and Bit Operations/Logical Operator', ['Not ' ph(k)], [-90 y+35 -60 y+55]);
    set_param(NO, 'Operator', 'NOT');
    add_line(mdl, ['Ref ' ph(k) '/1'], ['Cmp ' ph(k) '/1'], 'autorouting', 'smart');
    add_line(mdl, 'Carrier/1', ['Cmp ' ph(k) '/2'], 'autorouting', 'smart');
    add_line(mdl, ['Cmp ' ph(k) '/1'], ['Not ' ph(k) '/1'], 'autorouting', 'smart');
    gates = [gates, {['Cmp ' ph(k) '/1'], ['Not ' ph(k) '/1']}]; %#ok<AGROW>
end
MX = addb(mdl, 'simulink/Signal Routing/Mux', 'Gates', [0 420 5 560]);  set_param(MX, 'Inputs', '6');
for k = 1:6, add_line(mdl, gates{k}, sprintf('Gates/%d', k), 'autorouting', 'smart'); end
DT = addb(mdl, 'simulink/Signal Attributes/Data Type Conversion', 'To double', [40 475 80 505]);  set_param(DT, 'OutDataTypeStr', 'double');
GN = addb(mdl, 'simulink/Math Operations/Gain', 'Gate voltage', [110 475 150 505]);  set_param(GN, 'Gain', '15');
add_line(mdl, 'Gates/1', 'To double/1');  add_line(mdl, 'To double/1', 'Gate voltage/1');
DM = addb(mdl, 'simulink/Signal Routing/Demux', 'Split', [180 420 185 560]);  set_param(DM, 'Outputs', '6');
add_line(mdl, 'Gate voltage/1', 'Split/1');
GM = addb(mdl, sprintf('ee_lib/Semiconductors &\nConverters/Converters/Six-Pulse Gate Multiplexer'), 'Gate multiplexer', [300 420 400 520]);
for k = 1:6       % order: a upper, a lower, b upper, b lower, c upper, c lower
    SP = addb(mdl, 'nesl_utility/Simulink-PS Converter', sprintf('S-PS G%d', k), [220 405+25*k 250 420+25*k]);
    set_param(SP, 'Unit', '1', 'FilteringAndDerivatives', 'zero');
    add_line(mdl, sprintf('Split/%d', k), sprintf('S-PS G%d/1', k));
    pc(mdl, SP, 'R', 1, GM, 'L', k);
end
pc(mdl, GM, 'R', 1, CV, 'L', 1);
sig = {Isens(1),'R',1,'A'; Isens(2),'R',1,'A'; Isens(3),'R',1,'A'; CD,'R',1,'A'};
mux_out(mdl, sig, 'Y', [800 450]);    % Y = [ia ib ic Idc]
set_param(mdl, 'StopTime', 'IV.t_end', 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepAuto', ...
    'FixedStep', 'IV.dt', 'ReturnWorkspaceOutputs', 'on');
finish(mdl, root, 'Inverter test circuit: two-level IGBT bridge (V_on, R_on, anti-parallel diodes), 10 kHz sine-triangle PWM, R-L load');
end

%% ======================================================================
function build_pmsm(root)
mdl = new_model('bench_pmsm');
N   = addb(mdl, 'fl_lib/Electrical/Electrical Elements/Electrical Reference', 'Neutral', [120 470 140 490]);
SC  = addb(mdl, 'nesl_utility/Solver Configuration', 'Solver', [20 430 70 460]);
set_param(SC, 'UseLocalSolver', 'on', 'LocalSolverChoice', 'NE_TRAPEZOIDAL_ADVANCER', 'LocalSolverSampleTime', 'PM.dt');
pc(mdl, SC, 'R', 1, N, 'L', 1);
M = addb(mdl, 'ee_lib/Electromechanical/Permanent Magnet/PMSM', 'PMSM', [560 150 640 250]);
set_param(M, 'port_option', 'ee.enum.threePhasePort.expanded', 'nPolePairs', 'PM.p', 'pm_flux_linkage', 'PM.psi', ...
    'Ld', 'PM.L', 'Lq', 'PM.L', 'L0', 'PM.L', 'Rs', 'PM.Rs', 'J', 'PM.J', 'lam', '0', ...
    'angular_position_specify', 'on', 'angular_position_priority', 'High', 'angular_position', '0', ...
    'angular_velocity_specify', 'on', 'angular_velocity_priority', 'Low', 'angular_velocity', 'PM.w', ...
    'angular_velocity_unit', 'rad/s');                     % speed is imposed by the source
ph = 'abc';  shifts = {'PM.shift', 'PM.shift-120', 'PM.shift+120'};  Isens = zeros(1,3);  Vsens = zeros(1,3);
for k = 1:3
    y = 60 + 120*(k-1);
    E  = addb(mdl, 'fl_lib/Electrical/Electrical Sources/AC Voltage Source', ['V ' ph(k) ' source'], [100 y 140 y+50]);
    set_param(E, 'amp', 'PM.amp', 'shift', shifts{k}, 'frequency', 'PM.f');
    CI = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Current Sensor', ['I ' ph(k)], [260 y 300 y+40]);
    VV = addb(mdl, 'fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ['V ' ph(k)], [380 y+40 420 y+100]);
    pc(mdl, E, 'L', 1, CI, 'L', 1);  pc(mdl, CI, 'R', 2, M, 'L', k);  pc(mdl, CI, 'R', 2, VV, 'L', 1);
    pc(mdl, E, 'R', 1, N, 'L', 1);   pc(mdl, VV, 'R', 2, N, 'L', 1);
    Isens(k) = CI;  Vsens(k) = VV;
end
pc(mdl, M, 'L', 4, N, 'L', 1);                               % machine neutral
% mechanical side: speed source -> torque sensor -> rotor; friction rotor-to-case; case to reference
MR = addb(mdl, 'fl_lib/Mechanical/Rotational Elements/Mechanical Rotational Reference', 'Case', [700 380 720 400]);
WS = addb(mdl, 'fl_lib/Mechanical/Mechanical Sources/Ideal Angular Velocity Source', 'Speed source', [900 150 940 210]);
TS = addb(mdl, 'fl_lib/Mechanical/Mechanical Sensors/Ideal Torque Sensor', 'Shaft torque', [760 140 800 180]);
FR = addb(mdl, 'fl_lib/Mechanical/Rotational Elements/Rotational Friction', 'Iron + windage + constant loss', [720 260 760 300]);
set_param(FR, 'brkwy_trq', 'PM.Tf', 'Col_trq', 'PM.Tf', 'visc_coef', '0', 'brkwy_vel', '1e-3');
pc(mdl, M, 'R', 1, TS, 'R', 1);  pc(mdl, TS, 'L', 1, WS, 'L', 1);  pc(mdl, WS, 'R', 2, MR, 'L', 1);
pc(mdl, M, 'R', 2, MR, 'L', 1);  pc(mdl, FR, 'L', 1, M, 'R', 1);  pc(mdl, FR, 'R', 1, MR, 'L', 1);
CW = addb(mdl, 'simulink/Sources/Constant', 'Speed', [960 40 1010 70]);  set_param(CW, 'Value', 'PM.w');
SP = addb(mdl, 'nesl_utility/Simulink-PS Converter', 'S-PS w', [1040 45 1070 65]);
set_param(SP, 'Unit', 'rad/s', 'FilteringAndDerivatives', 'filter', 'InputFilterTimeConstant', '2e-3');
add_line(mdl, 'Speed/1', 'S-PS w/1');  pc(mdl, SP, 'R', 1, WS, 'R', 1);
sig = {Isens(1),'R',1,'A'; Isens(2),'R',1,'A'; Isens(3),'R',1,'A'; Vsens(1),'R',1,'V'; Vsens(2),'R',1,'V'; Vsens(3),'R',1,'V'; TS,'R',2,'N*m'};
mux_out(mdl, sig, 'Y', [1000 350]);    % Y = [ia ib ic va vb vc T_shaft]
set_param(mdl, 'StopTime', 'PM.t_end', 'SolverType', 'Fixed-step', 'SolverName', 'FixedStepAuto', ...
    'FixedStep', 'PM.dt', 'ReturnWorkspaceOutputs', 'on');
finish(mdl, root, 'PMSM test circuit: machine fed by three-phase voltage sources (i_d = 0), shaft held at constant speed, speed-dependent losses as friction');
end

%% ====================== helpers ======================
function mdl = new_model(mdl)
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
end

function h = addb(mdl, lib, name, pos)
h = add_block(lib, [mdl '/' name], 'Position', pos);
end

function pc(mdl, b1, s1, k1, b2, s2, k2)
% connect physical port k1 on side s1 ('L'/'R') of b1 to port k2 on side s2 of b2
p1 = get_param(b1, 'PortHandles');  p2 = get_param(b2, 'PortHandles');
add_line(mdl, p1.([s1 'Conn'])(k1), p2.([s2 'Conn'])(k2), 'autorouting', 'smart');
end

function ps_out(mdl, b, s, k, unit, var, xy)
nm = ['PS-S ' var];
c = add_block('nesl_utility/PS-Simulink Converter', [mdl '/' nm], 'Position', [xy(1) xy(2) xy(1)+30 xy(2)+20]);
set_param(c, 'Unit', unit);
pc(mdl, b, s, k, c, 'L', 1);
t = add_block('simulink/Sinks/To Workspace', [mdl '/log_' var], 'Position', [xy(1)+80 xy(2) xy(1)+150 xy(2)+20]);
set_param(t, 'VariableName', var, 'SaveFormat', 'Timeseries');
add_line(mdl, [nm '/1'], ['log_' var '/1']);
end

function mux_out(mdl, sig, var, xy)
n = size(sig, 1);
mx = add_block('simulink/Signal Routing/Mux', [mdl '/Mux ' var], 'Position', [xy(1)+80 xy(2) xy(1)+85 xy(2)+30*n]);
set_param(mx, 'Inputs', num2str(n));
for k = 1:n
    nm = sprintf('PS-S %s%d', var, k);
    c = add_block('nesl_utility/PS-Simulink Converter', [mdl '/' nm], 'Position', [xy(1) xy(2)+30*(k-1) xy(1)+30 xy(2)+30*(k-1)+20]);
    set_param(c, 'Unit', sig{k,4});
    pc(mdl, sig{k,1}, sig{k,2}, sig{k,3}, c, 'L', 1);
    add_line(mdl, [nm '/1'], sprintf('Mux %s/%d', var, k));
end
t = add_block('simulink/Sinks/To Workspace', [mdl '/log_' var], 'Position', [xy(1)+130 xy(2) xy(1)+200 xy(2)+20]);
set_param(t, 'VariableName', var, 'SaveFormat', 'Array');
add_line(mdl, sprintf('Mux %s/1', var), ['log_' var '/1']);
end

function finish(mdl, root, note)
try
    a = Simulink.Annotation([mdl '/' note]);  a.Position = [0 -40 900 -20];
catch
end
set_param(mdl, 'SaveTime', 'on', 'TimeSaveName', 'tout');
dst = fullfile(root, 'models', [mdl '.slx']);
save_system(mdl, dst);  close_system(mdl, 0);
fprintf('Built %s\n', dst);
end
