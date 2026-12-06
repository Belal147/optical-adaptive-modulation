function tr = build_traces(sc, modes, cfg)
%BUILD_TRACES  Simulate every block of a scenario in EVERY mode.
%   Matrices [nBlocks x nModes]: QdB, BERq, nErr, Prx, met.
%   Block k in mode m always uses seed sc.seed(k)+m, so every strategy
%   (fixed, manual, rule, PSO, oracle) sees identical measurements, and the
%   PSO can be evaluated by table look-up. A controller only reads the
%   column of the mode it actually used (causal).

nB = numel(sc.L);  nM = numel(modes);
z  = zeros(nB, nM);
tr = struct('QdB', z, 'BERq', z, 'nErr', z, 'Prx', z);
for k = 1:nB
    ch = struct('L', sc.L(k), 'alpha', sc.alpha(k), 'D', sc.D(k), ...
                'loss', sc.loss(k), 'noise', sc.noise(k));
    for m = 1:nM
        r = simulate_block(modes(m), ch, cfg, sc.seed(k) + m);
        tr.QdB(k, m)  = r.QdB;
        tr.BERq(k, m) = r.BERq;
        tr.nErr(k, m) = r.nErr;
        tr.Prx(k, m)  = r.Prx;
    end
end
tr.met = tr.BERq <= cfg.BERt;
end
