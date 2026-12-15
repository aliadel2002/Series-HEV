function B = make_battery(E_kWh, cell, Np)
% Battery pack model: cell layout, OCV table, resistance and limits.

if nargin < 2 || isempty(cell), cell = 'power'; end
OCV_350 = [300 322 332 336 339 342 345 349 355 364 380];
B.cell   = cell;
B.SOC_bp = 0:0.1:1;
B.eta_coul = 1.0;
switch lower(cell)
    case 'power'
        Ns = 292;  v_c = 1.2;  q_c = 6.5;
        if nargin < 3 || isempty(Np), Np = 1000 * E_kWh / (Ns * v_c * q_c); end
        B.Ns = Ns;  B.Np = Np;
        B.layout = sprintf('%ds%gp', Ns, round(Np, 3));
        V_nom   = Ns * v_c;
        B.Q_Ah  = Np * q_c;
        B.E_kWh = V_nom * B.Q_Ah / 1000;
        B.R_dis = Ns * (0.10 / 168) / Np;
        B.R_ch  = Ns * (0.15 / 168) / Np;
        B.I_max_dis = 100 * Np;
        B.I_max_ch  = 90 * Np;
        B.C_dis = B.I_max_dis / B.Q_Ah;
        B.C_ch  = B.I_max_ch / B.Q_Ah;
        B.SOC_min = 0.40;  B.SOC_max = 0.80;
        B.OCV_tb = OCV_350 * V_nom / 350;
    case 'hw8'
        V_nom = 350;
        B.E_kWh = E_kWh;  B.Q_Ah = 1000 * E_kWh / V_nom;
        B.R_dis = 0.5 * 45.7 / B.Q_Ah;  B.R_ch = B.R_dis;
        B.C_dis = 3;  B.C_ch = 3;
        B.I_max_dis = B.C_dis * B.Q_Ah;  B.I_max_ch = B.C_ch * B.Q_Ah;
        B.SOC_min = 0.30;  B.SOC_max = 0.80;
        B.OCV_tb = OCV_350;
        B.layout = 'HW8 pack';
    otherwise
        error('make_battery:cell', 'Unknown cell type ''%s''.', cell);
end
end
