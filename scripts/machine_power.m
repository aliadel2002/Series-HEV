function [P_elec, P_loss, T_lim, ok] = machine_power(T, w, M)
% PMSM electrical power and loss at a given torque and speed.

w = abs(w);
T_lim = min(M.T_pk, M.P_pk ./ max(w, eps));
T_lim(w > M.w_max * (1 + 1e-9)) = 0;

P_loss = M.kc .* T.^2 + M.ki .* w + M.kw .* w.^3 + M.P0;
P_loss(w == 0 & T == 0) = 0;
P_elec = T .* w + P_loss;
ok = abs(T) <= T_lim * (1 + 1e-9);
end
