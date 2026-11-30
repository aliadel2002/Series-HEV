%RUN_ROAD_LOAD  Run veh_roadload.slx on UDDS and HWFET, validate, and save the wheel demand.
%
%   0. Reference check: dt = 1 s, delta = 1 (HW3 model) against the HW3 feedback values
%   1. Production: dt = P.dt (0.1 s), delta = P.delta runs -> results/wheel_demand_<CYCLE>.mat
%      (t, v, a, F_trac, P_wheel, force components), used by every later Track B model.
%   2. results/road_load_summary.csv and results/road_load_<CYCLE>.png
%
%   Run from anywhere:  run('<...>/final-project/scripts/run_road_load.m')

root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'init_params.m'));
try, set(groot, 'DefaultFigureTheme', 'light'); catch, end
mdl    = 'veh_roadload';
resDir = fullfile(root, 'results');
load_system(fullfile(root, 'models', [mdl '.slx']));

cycles = {'UDDS', 'HWFET'};
E_ref  = struct('UDDS', 0.566, 'HWFET', 0.173);       % HW3 P4 feedback [kWh]
dts    = [1, P.dt];
rows   = {};

for c = 1:numel(cycles)
    for d = 1:numel(dts)
        Pc = P;  Pc.cycle = cycles{c};  Pc.dt = dts(d);
        if dts(d) == 1, Pc.delta = 1; end      % reproduces the HW3 model (m only) for the reference check
        [cy, Pc.t_end] = load_cycle(Pc.cycle);
        in = Simulink.SimulationInput(mdl);
        in = in.setVariable('P', Pc).setVariable('cyc', cy);
        out = sim(in);

        t  = out.P_wheel.Time;   Pw = out.P_wheel.Data(:);       % W
        v  = out.v.Data(:);      Ft = out.F_trac.Data(:);
        dt = Pc.dt;
        E_pos   = sum(Pw(Pw > 0)) * dt / 3.6e6;                  % kWh, rectangle rule (as in HW3)
        E_brake = -sum(Pw(Pw < 0)) * dt / 3.6e6;
        dist_km = sum(v) * dt / 1e3;
        [Ppk, ipk] = max(Pw);
        S = struct('cycle', Pc.cycle, 'dt_s', dt, 'E_pos_kWh', E_pos, 'E_brake_kWh', E_brake, ...
            'P_peak_kW', Ppk/1e3, 'P_min_kW', min(Pw)/1e3, 'F_trac_peak_N', max(Ft), ...
            'v_at_Ppeak_ms', v(ipk), 'distance_km', dist_km, 'E_ref_brake_kWh', NaN, 'pass', "");
        if dt == 1
            S.E_ref_brake_kWh = E_ref.(Pc.cycle);
            S.pass = string(abs(E_brake - S.E_ref_brake_kWh) / S.E_ref_brake_kWh < 0.01);
        end
        rows{end+1} = S; %#ok<SAGROW>
        fprintf('%-5s dt=%4.2f s | E+ %.3f kWh  E_brake %.3f kWh  Ppk %.1f kW  Pmin %.1f kW  d %.2f km %s\n', ...
            Pc.cycle, dt, E_pos, E_brake, Ppk/1e3, min(Pw)/1e3, dist_km, ...
            ifelse(dt == 1, sprintf('| TA %.3f -> %s', S.E_ref_brake_kWh, S.pass), ''));

        if dt == P.dt   % production run: save signals and plot
            W = struct('cycle', Pc.cycle, 'dt', dt, 't', t, 'v', v, 'a', out.a.Data(:), ...
                'F_trac', Ft, 'F_roll', out.F_roll.Data(:), 'F_aero', out.F_aero.Data(:), ...
                'F_acc', out.F_acc.Data(:), 'F_grad', out.F_grad.Data(:), 'P_wheel', Pw, ...
                'units', 's, m/s, m/s^2, N, W', 'P', Pc);
            save(fullfile(resDir, sprintf('wheel_demand_%s.mat', Pc.cycle)), '-struct', 'W');

            f = figure('Visible', 'off', 'Position', [100 100 900 700]);
            try, theme(f, 'light'); catch, try, f.Theme = 'light'; catch, end, end   % paper figures: light
            tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact');
            nexttile; plot(t, v * 3.6, 'LineWidth', 1); grid on; ylabel('Speed [km/h]');
            title(sprintf('%s road load (flat road, \\Deltat = %.1f s)', Pc.cycle, dt));
            nexttile; plot(t, Ft / 1e3, 'LineWidth', 1); grid on; ylabel('F_{trac} [kN]');
            nexttile; plot(t, Pw / 1e3, 'LineWidth', 1); grid on; hold on; yline(0, 'k:');
            ylabel('P_{wheel} [kW]'); xlabel('Time [s]');
            xlim(tl.Children, [0 Pc.t_end]);
            exportgraphics(f, fullfile(resDir, sprintf('road_load_%s.png', Pc.cycle)), 'Resolution', 150);
            close(f);
        end
    end
end

T = struct2table([rows{:}]);
writetable(T, fullfile(resDir, 'road_load_summary.csv'));
disp(T);
if any(T.pass == "false"), error('run_road_load:validation', 'dt = 1 s run does not match the TA reference.'); end

function out = ifelse(c, a, b), if c, out = a; else, out = b; end, end
