function [P_dc, I_dc, P_loss] = rectifier_dc(P_ac, V_dc, REC)
%RECTIFIER_DC  Three-phase diode bridge (Lecture 13): generator AC power -> DC bus.
%
%   [P_dc, I_dc, P_loss] = rectifier_dc(P_ac, V_dc, REC)     (element-wise)
%
%   P_ac   power delivered by the generator terminals [W], >= 0 (power flows one way only)
%   V_dc   DC bus voltage [V]
%   REC    struct from init_params (P.rect), REC.V_F = diode forward drop [V]
%
%   Two diodes conduct at any instant:  P_loss = 2*V_F*I_dc,
%   V_dc*I_dc = P_ac - 2*V_F*I_dc   ->   I_dc = P_ac / (V_dc + 2*V_F)

P_ac   = max(P_ac, 0);
I_dc   = P_ac ./ (V_dc + 2*REC.V_F);
P_loss = 2*REC.V_F .* I_dc;
P_dc   = V_dc .* I_dc;
end
