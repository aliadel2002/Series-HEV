function [I, V_t, P_loss, ok, V_oc] = battery_current(P_b, SOC, B)
% Battery current and terminal voltage for a given terminal power.

V_oc = interp1(B.SOC_bp, B.OCV_tb, min(max(SOC, 0), 1), 'linear');
R    = B.R_ch + (B.R_dis - B.R_ch) .* (P_b >= 0);
disc = V_oc.^2 - 4*R .* P_b;
I    = (V_oc - sqrt(max(disc, 0))) ./ (2*R);
V_t  = V_oc - R .* I;
P_loss = R .* I.^2;
ok   = disc >= 0 & I <= B.I_max_dis * (1 + 1e-9) & I >= -B.I_max_ch * (1 + 1e-9);
end
