function [P_dc, I_dc, P_loss, P_cond, P_sw] = inverter_dc(P_ac, V_dc, INV, I_pk)
% Inverter DC power and current for a given AC power.

c_sw   = INV.P_sw_ref ./ INV.I_ref .* (INV.f_sw ./ INV.f_ref) .* (V_dc ./ INV.V_ref);
R_on = 0;  if isfield(INV, 'R_on'), R_on = INV.R_on; end
P_cond = (6/pi) .* INV.V_on .* abs(I_pk) + 1.5 .* R_on .* I_pk.^2;
Pa     = P_ac + P_cond;
I_dc   = Pa ./ (V_dc - c_sw .* sign(Pa));
P_sw   = c_sw .* abs(I_dc);
P_loss = P_cond + P_sw;
P_dc   = V_dc .* I_dc;
end
