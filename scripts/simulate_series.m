function R = simulate_series(W, P, ctl)
% Simulate the series HEV over one drive cycle.

dt = W.dt;  t = W.t(:);  v = W.v(:);  F = W.F_trac(:);  N = numel(t);
F(v <= 0.05) = 0;

% Motor operating points
w  = v * P.G / P.r;
T  = F * P.r / P.G;
T(F > 0) = T(F > 0) / P.eta_fd;
T(F < 0) = T(F < 0) * P.eta_fd;
[~, ~, Tlim] = machine_power(T, w, P.mot);
T_req = T;
T = max(min(T, Tlim), -Tlim);
short_T = T_req > T + 1e-9;
Pe  = machine_power(T, w, P.mot);  Pe(w == 0 & T == 0) = 0;
V_nom = interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5);

% Time loop: controller, battery, SOC
SOC = zeros(N,1);  SOC(1) = ctl.SOC0;
P_gs = zeros(N,1);  on = false(N,1);  P_b = zeros(N,1);  I_b = zeros(N,1);  V_t = zeros(N,1);
P_dc = zeros(N,1);  P_inv_loss = zeros(N,1);  P_brake_dc = zeros(N,1);  P_bat_loss = zeros(N,1);
short_P = false(N,1);
state = false;
Pg_prev = 0;  P_avg = 0;
if strcmp(ctl.type, 'loadfollow'), a_f = dt / (ctl.tau_avg + dt); end
for k = 1:N
    Vb = V_nom;  if k > 1, Vb = V_t(k-1); end
    [Pdc_k, ~, Linv] = inverter_dc(Pe(k), Vb, P.inv, abs(T(k)) / P.mot.kt);
    switch ctl.type
        case 'thermostatic'
            if SOC(k) <= ctl.SOC_on,  state = true;  end
            if SOC(k) >= ctl.SOC_off, state = false; end
            Pg = state * ctl.P_on;
        case 'loadfollow'
            P_avg = P_avg + a_f * (Pdc_k - P_avg);
            Pcmd  = P_avg + ctl.K_soc * (ctl.SOC_tgt - SOC(k));
            if ~state && (Pcmd >= ctl.P_start || SOC(k) <= ctl.SOC_low), state = true;  end
            if  state && (Pcmd <  ctl.P_stop  && SOC(k) >= ctl.SOC_low + ctl.SOC_hyst), state = false; end
            if state
                Pg = min(max(Pcmd, ctl.P_min), ctl.P_max);
                Pg = min(max(Pg, Pg_prev - ctl.rate * dt), Pg_prev + ctl.rate * dt);
                Pg = max(Pg, ctl.P_min);
            else
                Pg = 0;
            end
            Pg_prev = Pg;
        otherwise
            error('simulate_series:ctl', 'Unknown controller type ''%s''.', ctl.type);
    end
    Pb = Pdc_k - Pg;
    [Pmax_dis, Pmax_ch] = battery_limits(SOC(k), P.bat);
    if Pb < -Pmax_ch
        excess = -Pmax_ch - Pb;
        cut = min(excess, max(-Pdc_k, 0));
        P_brake_dc(k) = cut;  Pdc_k = Pdc_k + cut;  Pb = Pb + cut;
        if Pb < -Pmax_ch, Pg = Pg - (-Pmax_ch - Pb); Pb = -Pmax_ch; end
    end
    if Pb > Pmax_dis
        short_P(k) = true;  Pb = Pmax_dis;
    end
    [I, Vt, Lb] = battery_current(Pb, SOC(k), P.bat);
    P_gs(k) = Pg;  on(k) = Pg > 0;  P_b(k) = Pb;  I_b(k) = I;  V_t(k) = Vt;  P_bat_loss(k) = Lb;
    P_dc(k) = Pdc_k;  P_inv_loss(k) = Linv;
    if k < N, SOC(k+1) = SOC(k) - P.bat.eta_coul * I * dt / (3600 * P.bat.Q_Ah); end
end

% Genset fuel on the optimal operating line
ool = P.gs.ool;
fuel = zeros(N,1);  wg = zeros(N,1);  Tg = zeros(N,1);
m = P_gs > 0;
fuel(m) = interp1(ool.P_dc, ool.fuel, P_gs(m), 'linear', 'extrap');
wg(m)   = interp1(ool.P_dc, ool.w,    P_gs(m), 'linear', 'extrap');
Tg(m)   = interp1(ool.P_dc, ool.T,    P_gs(m), 'linear', 'extrap');

% Totals
kWh = @(p) sum(p) * dt / 3.6e6;
d_m = sum(v) * dt;  d_mi = d_m / 1609.344;
R.cycle = W.cycle;  R.ctl = ctl;  R.dt = dt;
R.t = t;  R.v = v;  R.SOC = SOC;  R.P_dc = P_dc;  R.P_gs = P_gs;  R.P_b = P_b;  R.I_b = I_b;
R.V_t = V_t;  R.on = on;  R.fuel_gps = fuel;  R.w_eng = wg;  R.T_eng = Tg;  R.T_mot = T;  R.w_mot = w;
R.fuel_g   = sum(fuel) * dt;
R.dist_km  = d_m / 1e3;
R.mpg      = d_mi / (R.fuel_g / 1e3 / P.fuel.kg_per_gal);
R.SOC_end  = SOC(end) - P.bat.eta_coul * I_b(end) * dt / (3600 * P.bat.Q_Ah);
R.dSOC     = R.SOC_end - ctl.SOC0;
Voc_avg    = mean(interp1(P.bat.SOC_bp, P.bat.OCV_tb, [ctl.SOC0, R.SOC_end]));
dE_chem_J  = -R.dSOC * P.bat.Q_Ah * 3600 * Voc_avg;
R.fuel_corr_g = R.fuel_g + dE_chem_J / (P.fuel.LHV_J_per_g * P.gs.best.eta);
R.mpg_corr = d_mi / (R.fuel_corr_g / 1e3 / P.fuel.kg_per_gal);
R.n_starts = sum(diff([false; on]) > 0);
R.t_on_s   = sum(on) * dt;
R.Ah_throughput  = sum(abs(I_b)) * dt / 3600;
R.kWh_throughput = kWh(abs(P_b));
R.short_power_s  = sum(short_P | short_T) * dt;
R.SOC_min = min(SOC);  R.SOC_max = max(SOC);
R.I_max   = max(I_b);  R.I_min = min(I_b);
Pw = F .* v;  Pm = T .* w;
R.E.fuel      = R.fuel_g * P.fuel.LHV_J_per_g / 3.6e6;
R.E.gs_dc     = kWh(P_gs);
R.E.gs_loss   = R.E.fuel - R.E.gs_dc;
R.E.bat_loss  = kWh(P_bat_loss);
R.E.bat_dchem = -dE_chem_J / 3.6e6;
R.E.inv_loss  = kWh(P_inv_loss);
R.E.mot_loss  = kWh(Pe - Pm);
b = Pw < 0;
Pw_m = zeros(N,1);  Pw_m(b) = Pm(b) / P.eta_fd;
R.E.fd_loss   = kWh(Pm(Pm > 0) - Pw(Pm > 0)) + kWh(Pm(b) - Pw_m(b));
R.E.wheel_pos = kWh(Pw(Pw > 0));
R.E.wheel_brake  = kWh(-Pw(b));
R.E.regen_dc     = kWh(-P_dc(P_dc < 0));
R.E.brake_dc_cut = kWh(P_brake_dc);
R.E.friction  = kWh(-(Pw(b) - Pw_m(b))) + R.E.brake_dc_cut;
end

function [P_dis, P_ch] = battery_limits(SOC, B)
% Battery discharge and charge power limits.
Voc = interp1(B.SOC_bp, B.OCV_tb, min(max(SOC, 0), 1));
P_dis = min((Voc - B.R_dis * B.I_max_dis) * B.I_max_dis, Voc^2 / (4 * B.R_dis));
P_ch  = (Voc + B.R_ch * B.I_max_ch) * B.I_max_ch;
end
