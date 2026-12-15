function [P_dc, I_dc, P_loss] = rectifier_dc(P_ac, V_dc, REC)
% Diode rectifier DC power and current for a given AC power.

P_ac   = max(P_ac, 0);
I_dc   = P_ac ./ (V_dc + 2*REC.V_F);
P_loss = 2*REC.V_F .* I_dc;
P_dc   = V_dc .* I_dc;
end
