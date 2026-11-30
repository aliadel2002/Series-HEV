function [P_dc, I_dc, P_loss, P_cond, P_sw] = inverter_dc(P_ac, V_dc, INV, I_pk)
%INVERTER_DC  Two-level three-phase VSI: DC-side power and current for an AC-side power.
%
%   [P_dc, I_dc, P_loss, P_cond, P_sw] = inverter_dc(P_ac, V_dc, INV, I_pk)     (element-wise)
%
%   P_ac   power at the machine terminals [W] (> 0 motoring, < 0 regenerating)
%   V_dc   DC bus voltage [V]
%   INV    struct from init_params (P.inv)
%   I_pk   peak phase current [A]; for the PMSM, I_pk = |T|/k_t (machine struct field kt)
%
%   Conduction: in every leg one device (IGBT or its anti-parallel diode) carries the phase
%   current at all times, each dropping V_on. Averaged over a sinusoidal cycle,
%       P_cond = 3 * V_on * mean|i| = (6/pi) * V_on * I_pk
%   (checked against the Simscape IGBT-bridge circuit, scripts/validate_components.m; the
%   Lecture 29 approximation 2*V_on*I_dc underestimates it by 35-89 %).
%   Switching (Lecture 24, Problem 3): P_sw = P_sw_ref*(f_sw/f_ref) at the reference point
%   (2 kW at 10 kHz, about 89 kW DC input), scaled with current and bus voltage:
%       P_sw = c_sw*|I_dc|,  c_sw = P_sw_ref/I_ref*(f_sw/f_ref)*(V_dc/V_ref)
%   Power balance V_dc*I_dc = P_ac + P_cond + c_sw*|I_dc|  gives
%       I_dc = (P_ac + P_cond) / (V_dc - c_sw*sign(P_ac + P_cond))

c_sw   = INV.P_sw_ref ./ INV.I_ref .* (INV.f_sw ./ INV.f_ref) .* (V_dc ./ INV.V_ref);
P_cond = (6/pi) .* INV.V_on .* abs(I_pk);
Pa     = P_ac + P_cond;
I_dc   = Pa ./ (V_dc - c_sw .* sign(Pa));
P_sw   = c_sw .* abs(I_dc);
P_loss = P_cond + P_sw;
P_dc   = V_dc .* I_dc;
end
