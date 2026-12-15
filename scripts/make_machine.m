function M = make_machine(name, P_pk, P_cont, n_max, x, f_wind, V_bus)
% PMSM torque limits and loss model for a given rating.

if nargin < 6 || isempty(f_wind), f_wind = 0.01; end
if nargin < 7 || isempty(V_bus),  V_bus  = 342;  end

ref = struct('kc', 0.05, 'ki', 0.6, 'kw', 1e-5, 'P0', 400, 'T', 200, 'w', 1200);

M.name   = name;
M.P_pk   = P_pk;
M.P_cont = P_cont;
M.n_max  = n_max;
M.x      = x;
M.w_max  = n_max * 2*pi/60;
M.w_b    = M.w_max / x;
M.T_pk   = P_pk / M.w_b;
M.T_cont = P_cont / M.w_b;

kT = M.T_pk / ref.T;   kS = M.w_max / ref.w;
M.kc = ref.kc * kS / kT;
M.ki = ref.ki * kT;
M.P0 = ref.P0 * kT * kS;
M.kw_P6 = ref.kw * kT / kS^2;
M.f_wind = f_wind;
M.kw = f_wind * P_pk / M.w_max^3;

M.p   = 4;
M.psi = (V_bus / sqrt(3)) / (M.p * M.w_b);
M.kt  = 1.5 * M.p * M.psi;
end
