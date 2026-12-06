function model = characterize_modes(modes, cfg)
%CHARACTERIZE_MODES  Sweep channel conditions for every mode, record Q and BER.
%   model.Lgrid [km], model.QdB and model.BERq [nL x nModes] (nominal fiber);
%   QdB is also the controller's prediction table; model.Lmax [km];
%   model.map      = best mode (0 = none) over fiber length x extra loss
%   model.mapNoise = best mode over fiber length x receiver noise increase

nM = numel(modes);
ch = struct('L', 0, 'alpha', cfg.alpha, 'D', cfg.D, 'loss', 0, 'noise', 0);

% 1) Q vs fiber length
model.Lgrid = (0:2.5:180)';
model.QdB   = zeros(numel(model.Lgrid), nM);
model.BERq  = zeros(numel(model.Lgrid), nM);
for m = 1:nM
    for i = 1:numel(model.Lgrid)
        ch.L = model.Lgrid(i);
        r = simulate_block(modes(m), ch, cfg, 1e5 + 1000*m + i);
        model.QdB(i, m)  = r.QdB;
        model.BERq(i, m) = r.BERq;
    end
end
model.Lmax = zeros(nM, 1);
for m = 1:nM
    ok = find(model.QdB(:, m) >= cfg.QdBt, 1, 'last');
    if ~isempty(ok), model.Lmax(m) = model.Lgrid(ok); end
end

% 2) feasibility maps: highest-throughput mode meeting the target
model.mapL     = 0:10:120;
model.mapLoss  = 0:2:12;          % extra loss [dB]
model.mapNoise = 0:4:24;          % receiver noise increase [dB]
model.map      = zeros(numel(model.mapLoss), numel(model.mapL));
model.mapN     = zeros(numel(model.mapNoise), numel(model.mapL));
for a = 1:numel(model.mapL)
    for b = 1:numel(model.mapLoss)
        ch.L = model.mapL(a);  ch.loss = model.mapLoss(b);  ch.noise = 0;
        model.map(b, a) = best_mode(ch, modes, cfg, 2e5 + 100*a + 10*b);
        ch.loss = 0;  ch.noise = model.mapNoise(b);
        model.mapN(b, a) = best_mode(ch, modes, cfg, 3e5 + 100*a + 10*b);
    end
end
model.Rb    = [modes.Rb]';
model.Ptx   = [modes.Ptx_dBm]';
model.names = {modes.name};
end

function best = best_mode(ch, modes, cfg, seed)
% highest-rate mode with Q >= target (ties: higher Q); 0 = none
best = 0; bestQ = -Inf;
for m = 1:numel(modes)
    r = simulate_block(modes(m), ch, cfg, seed + m);
    better = best == 0 || modes(m).Rb > modes(best).Rb || ...
             (modes(m).Rb == modes(best).Rb && r.QdB > bestQ);
    if r.QdB >= cfg.QdBt && better
        best = m; bestQ = r.QdB;
    end
end
end
