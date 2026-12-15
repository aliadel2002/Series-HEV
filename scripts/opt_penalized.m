function f = opt_penalized(x, ctl, P, W)
% Objective with constraint penalties, used by ga.
o = opt_objective(x, ctl, P, W);
f = o.Fval + 10 * sum(max(o.Ineq, 0));
end
