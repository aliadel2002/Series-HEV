function [I, V_t, P_loss, ok, V_oc] = battery_current(P_b, SOC, B)
%BATTERY_CURRENT  R_int battery model: current and terminal voltage for a terminal power.
%
%   [I, V_t, P_loss, ok, V_oc] = battery_current(P_b, SOC, B)     (element-wise)
%
%   P_b    power out of the battery terminals [W] (> 0 discharge, < 0 charge)
%   SOC    state of charge [-] (0..1)
%   B      struct from make_battery (R_dis when discharging, R_ch when charging)
%
%   V_t = V_oc(SOC) - R*I,  P_b = V_t*I  ->  R*I^2 - V_oc*I + P_b = 0
%   I   = (V_oc - sqrt(V_oc^2 - 4*R*P_b)) / (2R)   (the root with the smaller |I|)
%   ok  false where P_b exceeds V_oc^2/(4R) or the current is outside [-I_max_ch, I_max_dis].
%   SOC update (Coulomb counting):  SOC(k+1) = SOC(k) - eta*I*dt / (3600*Q_Ah)

V_oc = interp1(B.SOC_bp, B.OCV_tb, min(max(SOC, 0), 1), 'linear');
R    = B.R_ch + (B.R_dis - B.R_ch) .* (P_b >= 0);
disc = V_oc.^2 - 4*R .* P_b;
I    = (V_oc - sqrt(max(disc, 0))) ./ (2*R);
V_t  = V_oc - R .* I;
P_loss = R .* I.^2;
ok   = disc >= 0 & I <= B.I_max_dis * (1 + 1e-9) & I >= -B.I_max_ch * (1 + 1e-9);
end
