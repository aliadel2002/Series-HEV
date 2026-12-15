% Parameters for all models and scripts. Creates P (parameters) and cyc (drive cycle).

here = fileparts(mfilename('fullpath'));
addpath(here, fullfile(here, 'models'), fullfile(here, 'scripts'));

% Vehicle
P.m     = 1500;     % mass [kg]
P.Cr    = 0.01;     % rolling resistance coefficient
P.Cd    = 0.32;     % drag coefficient
P.A     = 2.3;      % frontal area [m^2]
P.rho   = 1.2;      % air density [kg/m^3]
P.g     = 9.81;     % gravity [m/s^2]
P.alpha_deg = 0;    % road grade [deg]

% Driveline
P.G     = 8;        % final drive ratio
P.r     = 0.30;     % wheel radius [m]
P.eta_fd = 0.95;    % final drive efficiency
P.delta  = 1.05;    % rotating mass factor
P.mu     = 0.9;     % tire road adhesion coefficient
P.w_drive = 0.6;    % weight share on the driven axle

% Traction motor: name, peak power [W], continuous power [W], max speed [rpm], speed ratio
P.mot = make_machine('Traction motor', 85e3, 55e3, 9500, 4);

% Rectifier
P.rect.V_F = 0.8;           % diode forward drop [V]

% Traction inverter
P.inv.V_on     = 0.81;      % device threshold voltage [V]
P.inv.R_on     = 2.97e-3;   % device on resistance [ohm]
P.inv.P_sw_ref = 2e3;       % switching loss at the reference point [W]
P.inv.f_ref    = 10e3;      % reference switching frequency [Hz]
P.inv.f_sw     = 10e3;      % switching frequency [Hz]
P.inv.V_ref    = 400;       % reference DC voltage [V]
P.inv.I_ref    = 89.3e3/400;% reference DC current [A]

% Battery: 292 cells in series, 2 strings in parallel
P.bat = make_battery([], 'power', 2);

% Fuel
P.fuel.kWh_per_gal = 33.7;  % energy per gallon [kWh/gal]
P.fuel.kg_per_gal  = 2.82;  % mass per gallon [kg/gal]
P.fuel.LHV_J_per_g = P.fuel.kWh_per_gal * 3.6e6 / (P.fuel.kg_per_gal * 1e3);   % heating value [J/g]

% Genset: rated DC power [W]
P.gs  = make_genset(60e3, P);
P.gen = P.gs.gen;

% Vehicle mass vs component size (off by default)
P.massmodel.on             = false;
P.massmodel.kg_per_kWh_bat = 1000 / 46;   % battery [kg/kWh]
P.massmodel.kg_per_kW_eng  = 0.494828;    % engine [kg/kW]
P.massmodel.kg_per_kW_em   = 0.0639176;   % electric machine [kg/kW]
P.massmodel.ref = struct('E_bat_kWh', P.bat.E_kWh, 'P_mot_W', P.mot.P_pk, ...
                         'P_eng_W', P.gs.P_eng_max, 'P_gen_W', P.gen.P_pk);

% Controllers
P.ctl.SOC0 = 0.60;                          % initial SOC
% Thermostatic
P.ctl.th.type    = 'thermostatic';
P.ctl.th.SOC0    = P.ctl.SOC0;
P.ctl.th.SOC_on  = 0.55;                    % genset on at or below this SOC
P.ctl.th.SOC_off = 0.65;                    % genset off at or above this SOC
P.ctl.th.P_on    = P.gs.best.P_dc;          % genset power when on [W]
% Load following
P.ctl.lf.type     = 'loadfollow';
P.ctl.lf.SOC0     = P.ctl.SOC0;
P.ctl.lf.SOC_tgt  = 0.60;                   % target SOC
P.ctl.lf.K_soc    = 150e3;                  % SOC gain [W]
P.ctl.lf.tau_avg  = 30;                     % demand averaging time [s]
P.ctl.lf.P_min    = 5e3;                    % min genset power when on [W]
P.ctl.lf.P_max    = P.gs.P_dc_rated;        % max genset power [W]
P.ctl.lf.P_start  = 6e3;                    % start power [W]
P.ctl.lf.P_stop   = 4e3;                    % stop power [W]
P.ctl.lf.SOC_low  = 0.45;                   % genset always on at or below this SOC
P.ctl.lf.SOC_hyst = 0.05;                   % SOC hysteresis
P.ctl.lf.rate     = 2e3;                    % genset power rate limit [W/s]

% Performance targets
P.t0_60_max   = 9;      % 0 to 60 mph time [s]
P.v_grade_kmh = 100;    % grade speed [km/h]
P.grade_deg   = 5;      % grade [deg]
P.v_max_kmh   = 130;    % max sustained speed [km/h]

% Simulation
P.dt     = 0.1;         % time step [s]
P.mph2ms = 0.44704;     % mph to m/s
P.cycle  = 'UDDS';      % drive cycle
[cyc, P.t_end] = load_cycle(P.cycle);
