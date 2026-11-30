function [P_elec, P_loss, T_lim, ok] = machine_power(T, w, M)
%MACHINE_POWER  Electrical power of a PMSM (motor or generator) at shaft torque T and speed w.
%
%   [P_elec, P_loss, T_lim, ok] = machine_power(T, w, M)     (element-wise, any array size)
%
%   T      shaft torque [N m]: > 0 motoring, < 0 generating (regen / genset)
%   w      shaft speed  [rad/s], >= 0
%   M      machine struct from make_machine
%   P_elec electrical power into the machine terminals [W] = T*w + P_loss
%          (> 0 drawn when motoring, < 0 delivered when generating)
%   P_loss kc*T^2 + ki*w + kw*w^3 + P0 [W] (zero when the machine is stopped with no torque)
%   T_lim  available torque magnitude min(T_pk, P_pk/w), 0 above w_max [N m]
%   ok     true where |T| <= T_lim

w = abs(w);
T_lim = min(M.T_pk, M.P_pk ./ max(w, eps));
T_lim(w > M.w_max * (1 + 1e-9)) = 0;

P_loss = M.kc .* T.^2 + M.ki .* w + M.kw .* w.^3 + M.P0;
P_loss(w == 0 & T == 0) = 0;
P_elec = T .* w + P_loss;
ok = abs(T) <= T_lim * (1 + 1e-9);
end
