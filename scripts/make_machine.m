function M = make_machine(name, P_pk, P_cont, n_max, x, f_wind, V_bus)
%MAKE_MACHINE  PMSM envelope and loss model (motor or generator), scaled from the HW3 P6 loss law.
%
%   M = make_machine(name, P_pk, P_cont, n_max, x)
%   M = make_machine(name, P_pk, P_cont, n_max, x, f_wind, V_bus)
%
%   Envelope:  T_max(w) = min(T_pk, P_pk / w)  for 0 <= w <= w_max,  w_b = w_max / x
%   Loss law:  P_loss = kc*T^2 + ki*w + kw*w^3 + P0     (same law motoring and generating)
%
%   Reference: HW3 P6 coefficients kc = 0.05, ki = 0.6, kw = 1e-5, P0 = 400 W, defined on
%   the P6 map range T_ref = 200 N m, w_ref = 1200 rad/s. Torque is scaled by
%   kT = T_pk / T_ref and speed by kS = w_max / w_ref; losses scale with power (kT*kS), so the
%   efficiency at the same relative point (T/T_pk, w/w_max) equals the P6 map:
%       kc' = kc*kS/kT,  ki' = ki*kT,  kw' = kw*kT/kS^2,  P0' = P0*kT*kS
%   Windage exception: kw' is set so that windage at w_max equals f_wind*P_pk
%   (default 1 %). The P6 value gives about 12 % of rated power at maximum speed.
%
%   Electrical constants (used for the inverter's phase current): p = 4 pole pairs, magnet flux
%   psi set so the back-EMF peak equals V_bus/sqrt(3) at base speed (default V_bus = 342 V,
%   battery OCV at 50 % SOC), torque constant k_t = 1.5*p*psi, phase current I_pk = |T|/k_t (i_d = 0).

if nargin < 6 || isempty(f_wind), f_wind = 0.01; end
if nargin < 7 || isempty(V_bus),  V_bus  = 342;  end

ref = struct('kc', 0.05, 'ki', 0.6, 'kw', 1e-5, 'P0', 400, 'T', 200, 'w', 1200);

M.name   = name;
M.P_pk   = P_pk;                        % peak power             [W]
M.P_cont = P_cont;                      % continuous power       [W]
M.n_max  = n_max;                       % max speed              [rpm]
M.x      = x;                           % constant-power speed ratio w_max/w_b [-]
M.w_max  = n_max * 2*pi/60;             % [rad/s]
M.w_b    = M.w_max / x;                 % base speed             [rad/s]
M.T_pk   = P_pk / M.w_b;                % peak torque            [N m]
M.T_cont = P_cont / M.w_b;              % continuous torque      [N m]

kT = M.T_pk / ref.T;   kS = M.w_max / ref.w;
M.kc = ref.kc * kS / kT;                % copper     [W/(N m)^2]
M.ki = ref.ki * kT;                     % iron       [W/(rad/s)]
M.P0 = ref.P0 * kT * kS;                % constant   [W]
M.kw_P6 = ref.kw * kT / kS^2;           % windage, pure P6 scaling (kept for the sensitivity check)
M.f_wind = f_wind;
M.kw = f_wind * P_pk / M.w_max^3;       % windage    [W/(rad/s)^3]

M.p   = 4;                              % pole pairs             [-]
M.psi = (V_bus / sqrt(3)) / (M.p * M.w_b);   % magnet flux linkage [Wb]
M.kt  = 1.5 * M.p * M.psi;              % torque constant (i_d = 0) [N m/A]
end
