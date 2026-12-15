function [out, D, Q] = opt_objective(x, ctl, P, W)
% Objective and constraints for one design.

Q = P;
Q.mot = make_machine('Traction motor', x(1) * 1e3, P.mot.P_cont / P.mot.P_pk * x(1) * 1e3, P.mot.n_max, P.mot.x);
Q.gs  = make_genset(x(2) * 1e3, P);  Q.gen = Q.gs.gen;
Q.bat = make_battery([], P.bat.cell, round(x(3)));
Q.G   = x(4);
switch ctl
    case 'th'
        c = P.ctl.th;  c.P_on = Q.gs.best.P_dc;
        c.SOC_on = x(5);  c.SOC_off = x(5) + x(6);  c.SOC0 = x(5) + x(6) / 2;
    case 'lf'
        c = P.ctl.lf;  c.P_max = Q.gs.P_dc_rated;
        c.K_soc = x(5) * 1e3;  c.tau_avg = x(6);
    otherwise
        error('opt_objective:ctl', 'Unknown controller ''%s''.', ctl);
end
Q.ctl.(ctl) = c;
D = evaluate_design(Q, W, struct(ctl, c));
C = D.(ctl);
out.Fval = 100 * (0.55 / C.mpg_c_u + 0.45 / C.mpg_c_h);
g = [D.g_static; C.g .* [1; 100; 100; 100; 100]];
out.Ineq = g(:)';
end
