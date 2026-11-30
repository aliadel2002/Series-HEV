%INIT_PARAMS  Parameter initialization for the ECE 51018 final project (Track B, series HEV).
%
%   Run this before simulating any model in final-project/models (the models also
%   call it automatically from their InitFcn if P is missing).
%   Creates in the base workspace:
%     P    - parameter struct (all models read their constants from P)
%     cyc  - drive cycle [t (s), speed (mph)] for the cycle named in P.cycle
%
%   To switch cycle:  P.cycle = 'HWFET'; [cyc, P.t_end] = load_cycle(P.cycle);
%   or use Simulink.SimulationInput (see scripts/run_road_load.m).

here = fileparts(mfilename('fullpath'));
addpath(here, fullfile(here, 'models'), fullfile(here, 'scripts'));

%% ---- Vehicle (final-project handout, "Starting Point" table) ----
P.m     = 1500;     % vehicle mass                      [kg]
P.Cr    = 0.01;     % rolling resistance coefficient    [-]
P.Cd    = 0.32;     % aerodynamic drag coefficient      [-]
P.A     = 2.3;      % frontal area                      [m^2]
P.rho   = 1.2;      % air density                       [kg/m^3]
P.g     = 9.81;     % gravitational acceleration        [m/s^2]
P.alpha_deg = 0;    % road grade                        [deg]  (drive cycles are flat)

%% ---- Driveline ----
P.G     = 8;        % final drive ratio                 [-]
P.r     = 0.30;     % wheel radius                      [m]
P.eta_fd = 0.95;    % final drive + differential efficiency (assumed) [-]
P.delta  = 1.05;    % rotating-mass factor (wheel + rotor inertia), road-load model and sizing [-]
P.mu     = 0.9;     % tire-road adhesion coefficient, dry asphalt (assumed) [-]
P.w_drive = 0.6;    % share of vehicle weight on the driven axle (FWD, assumed) [-]

%% ---- Traction motor (nominal size from scripts/size_motor.m) ----
% make_machine(name, P_pk [W], P_cont [W], n_max [rpm], x = w_max/w_b): envelope plus the
% scaled P6 loss law. Gives w_b = 2375 rpm, T_pk = 342 N m, T_cont = 221 N m.
P.mot = make_machine('Traction motor', 85e3, 55e3, 9500, 4);

%% ---- Genset electrical side ----
% Generator on the engine shaft (direct drive, engine max 6600 rpm). Rating is a
% placeholder until the genset is sized (step 4).
P.gen  = make_machine('Generator', 40e3, 40e3, 6600, 2);
P.rect.V_F = 0.8;           % diode forward drop (HW7 Boost_DCDC diode)         [V]

%% ---- Traction inverter (Lecture 29 Problem 3 conduction, Lecture 24 Problem 3 switching) ----
P.inv.V_on     = 2;         % on-state drop per conducting device               [V]
P.inv.P_sw_ref = 2e3;       % switching loss at the reference point             [W]
P.inv.f_ref    = 10e3;      % reference switching frequency                     [Hz]
P.inv.f_sw     = 10e3;      % switching frequency used                          [Hz]
P.inv.V_ref    = 400;       % reference DC-link voltage (Lecture 29)            [V]
P.inv.I_ref    = 89.3e3/400;% reference DC current (89.3 kW DC input, L24 P3)   [A]

%% ---- Battery (directly on the DC bus, no DC-DC converter) ----
P.bat = make_battery(5, 'power');   % energy [kWh], power cells (Lecture 32 HEV pack R and C-rate, HW8 OCV table)

%% ---- Performance targets ----
P.t0_60_max   = 9;      % 0-60 mph time                 [s]
P.v_grade_kmh = 100;    % gradeability speed            [km/h]
P.grade_deg   = 5;      % gradeability grade            [deg]
P.v_max_kmh   = 130;    % max sustained speed (genset alone) [km/h]

%% ---- Simulation ----
P.dt     = 0.1;         % fixed step [s]
P.mph2ms = 0.44704;     % mph -> m/s
P.cycle  = 'UDDS';      % default drive cycle: 'UDDS' or 'HWFET'
[cyc, P.t_end] = load_cycle(P.cycle);
