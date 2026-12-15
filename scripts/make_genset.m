function GS = make_genset(P_dc_rated, P)
% Genset model: engine, generator and rectifier, fuel in and DC power out.

E = load(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data', 'honda_L15B7.mat'));
V_bus = interp1(P.bat.SOC_bp, P.bat.OCV_tb, 0.5);
P_eng_Honda = max(E.ft_torque_Nm .* E.ft_speed_radps);
Fmap = griddedInterpolant({E.torque_Nm, E.speed_radps}, E.fuel_gps, 'linear', 'nearest');
Tmax_H = @(w) interp1(E.ft_speed_radps, E.ft_torque_Nm, w, 'linear', 0);

w_min = 1000 * pi/30;  w_max = 6600 * pi/30;
wv = linspace(w_min, w_max, 140);

k = P_dc_rated / (0.96 * P_eng_Honda);
for it = 1:6
    G = make_machine('Generator', k * P_eng_Honda, k * P_eng_Honda, 6600, 2);
    Tf = min(k * Tmax_H(wv), min(G.T_pk, G.P_pk ./ wv));
    Pdc_full = rectifier_dc(-machine_power(-Tf, wv, G), V_bus, P.rect);
    k = k * P_dc_rated / max(Pdc_full);
end
G = make_machine('Generator', k * P_eng_Honda, k * P_eng_Honda, 6600, 2);

r  = linspace(0.02, 1, 150)';
Tl = min(k * Tmax_H(wv), min(G.T_pk, G.P_pk ./ wv));
TT = r * Tl;  WW = repmat(wv, numel(r), 1);
FU = k * Fmap(TT / k, WW);
PAC = -machine_power(-TT, WW, G);
PDC = rectifier_dc(PAC, V_bus, P.rect);

Pq = (0.5e3 : 0.25e3 : floor(max(PDC(:)) / 250) * 250)';
ool = struct('P_dc', Pq, 'w', nan(size(Pq)), 'T', nan(size(Pq)), 'fuel', inf(size(Pq)));
for j = 1:numel(wv)
    pc = PDC(:, j);  ok = [true; diff(pc) > 0];
    pc = pc(ok);  fc = FU(ok, j);  tc = TT(ok, j);
    in = Pq >= pc(1) & Pq <= pc(end);
    f  = interp1(pc, fc, Pq(in));  t = interp1(pc, tc, Pq(in));
    idx = find(in);  better = f < ool.fuel(idx);
    ool.fuel(idx(better)) = f(better);  ool.T(idx(better)) = t(better);  ool.w(idx(better)) = wv(j);
end
ool.bsfc_dc = ool.fuel ./ (ool.P_dc / 3.6e6);
ool.eta     = ool.P_dc ./ (ool.fuel * P.fuel.LHV_J_per_g);
[~, ib] = min(ool.bsfc_dc);

GS.P_dc_rated = P_dc_rated;
GS.k          = k;
GS.P_eng_max  = k * P_eng_Honda;
GS.disp_L     = k * E.displacement_L;
GS.gen        = G;
GS.V_bus      = V_bus;
GS.ool        = ool;
GS.best       = struct('P_dc', ool.P_dc(ib), 'w', ool.w(ib), 'T', ool.T(ib), 'fuel', ool.fuel(ib), ...
                       'bsfc_dc', ool.bsfc_dc(ib), 'eta', ool.eta(ib));
GS.grid       = struct('w', WW, 'T', TT, 'fuel', FU, 'P_dc', PDC, 'T_avail', Tl, 'w_vec', wv);
GS.engine     = E;
end
