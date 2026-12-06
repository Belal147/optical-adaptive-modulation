function out = pso_optimize(fun, lb, ub, x0, opt, seed)
%PSO_OPTIMIZE  Particle swarm minimisation of fun(x) with lb <= x <= ub.
%   Init : random positions (fixed seed), particle 1 = x0 (rule-based design)
%   Update: v = w v + c1 r1 (pbest-x) + c2 r2 (gbest-x), w: opt.w(1)->opt.w(2)
%   Stop : opt.maxIt iterations or opt.stall iterations without improvement
%   out.x, out.f, out.hist (best f per iteration), out.nEval, out.time [s]

t0 = tic;
rng(seed, 'twister');
nP = opt.nP;  d = numel(lb);
LB = repmat(lb, nP, 1);  UB = repmat(ub, nP, 1);  span = UB - LB;

X = LB + rand(nP, d).*span;
X(1, :) = x0;
V = 0.2*(rand(nP, d) - 0.5).*span;
F = zeros(nP, 1);
for i = 1:nP, F(i) = fun(X(i, :)); end
P = X;  PF = F;
[gf, g] = min(PF);  G = P(g, :);
out.hist = [];  stall = 0;  nEval = nP;

for it = 1:opt.maxIt
    w = opt.w(1) - (opt.w(1) - opt.w(2))*(it-1)/(opt.maxIt-1);
    V = w*V + opt.c1*rand(nP, d).*(P - X) + opt.c2*rand(nP, d).*(repmat(G, nP, 1) - X);
    V = max(min(V, 0.5*span), -0.5*span);
    X = max(min(X + V, UB), LB);
    for i = 1:nP
        F(i) = fun(X(i, :));
        if F(i) < PF(i), PF(i) = F(i); P(i, :) = X(i, :); end
    end
    nEval = nEval + nP;
    [fnew, g] = min(PF);
    if fnew < gf - 1e-6, stall = 0; else stall = stall + 1; end
    if fnew < gf, gf = fnew; G = P(g, :); end
    out.hist(it) = gf;
    if stall >= opt.stall, break; end
end
out.x = G;  out.f = gf;  out.nEval = nEval;  out.time = toc(t0);
end
