function B = make_battery(E_kWh, cell)
%MAKE_BATTERY  Battery pack on the DC bus: OCV(SOC) table, internal resistance, current limits.
%
%   B = make_battery(E_kWh)            power cells (default)
%   B = make_battery(E_kWh, 'power')   power cells
%   B = make_battery(E_kWh, 'hw8')     HW8 energy cells
%
%   OCV(SOC): HW8 pack table (300 ... 380 V, about 342 V at 50 % SOC) for both cell types.
%   Capacity Q = 1000*E_kWh / 350 V (as in HW8: 16 kWh -> 45.7 Ah).
%
%   'power': resistance and C-rate limits of the HEV pack in Lecture 32 (2004 Prius,
%   201.6 V, 6.5 Ah, R = 0.10 ohm discharging / 0.15 ohm charging, 100 A / 90 A max,
%   SOC window 40-80 %). The resistance-capacity product R*Q of that pack is scaled to
%   this pack's voltage (R grows with the number of series cells, about 350/201.6):
%       R_dis = 0.10*6.5*(350/201.6)/Q,   R_ch = 0.15*6.5*(350/201.6)/Q
%       I_max_dis = (100/6.5)*Q (15.4C),  I_max_ch = (90/6.5)*Q (13.8C)
%   That pack is NiMH; Li-ion has a higher specific power (book Table 11.2), so these
%   values are conservative for a Li-ion power cell.
%   'hw8': HW8 Given Parameters, R = 0.5 ohm at 45.7 Ah (R*Q constant), 3C both directions,
%   SOC window 30-80 %.

if nargin < 2 || isempty(cell), cell = 'power'; end
V_nom = 350;
B.cell   = cell;
B.E_kWh  = E_kWh;
B.Q_Ah   = 1000 * E_kWh / V_nom;                   % capacity            [Ah]
switch lower(cell)
    case 'power'
        k_V = V_nom / 201.6;
        B.R_dis = 0.10 * 6.5 * k_V / B.Q_Ah;       % discharge resistance [ohm]
        B.R_ch  = 0.15 * 6.5 * k_V / B.Q_Ah;       % charge resistance    [ohm]
        B.C_dis = 100 / 6.5;                       % discharge limit      [1/h]
        B.C_ch  = 90 / 6.5;                        % charge limit         [1/h]
        B.SOC_min = 0.40;  B.SOC_max = 0.80;
    case 'hw8'
        B.R_dis = 0.5 * 45.7 / B.Q_Ah;
        B.R_ch  = B.R_dis;
        B.C_dis = 3;  B.C_ch = 3;
        B.SOC_min = 0.30;  B.SOC_max = 0.80;
    otherwise
        error('make_battery:cell', 'Unknown cell type ''%s''.', cell);
end
B.I_max_dis = B.C_dis * B.Q_Ah;                    % discharge current limit [A]
B.I_max_ch  = B.C_ch  * B.Q_Ah;                    % charge current limit    [A]
B.SOC_bp = 0:0.1:1;                                % [-]
B.OCV_tb = [300 322 332 336 339 342 345 349 355 364 380];   % [V]
B.eta_coul = 1.0;                                  % Coulombic efficiency [-]
end
