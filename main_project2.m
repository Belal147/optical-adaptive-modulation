%% MAIN_PROJECT2  Adaptive modulation and bit-rate selection for a fiber link
%  Runs every required experiment. Output: results/results_summary.txt and
%  results/figures/*.png. First run ~5-10 min; later runs reuse the cached
%  simulations (set FORCE = true after changing config_link.m).
clear; close all; clc;
FORCE = false;

[cfg, modes] = config_link();
nM = numel(modes);  names = {modes.name};

% results folder (falls back to the temp folder if not writable)
if exist(cfg.resultsDir, 'dir') ~= 7 && ~mkdir(cfg.resultsDir)
    cfg.resultsDir = fullfile(tempdir, 'OpticalProject2_results');
    mkdir(cfg.resultsDir);
end
figDir = fullfile(cfg.resultsDir, 'figures');
if exist(figDir, 'dir') ~= 7, mkdir(figDir); end
logFile = fullfile(cfg.resultsDir, 'results_summary.txt');
diary off;                               % close a log left open by a stopped run
if exist(logFile, 'file') == 2, delete(logFile); end
diary(logFile);                          % everything printed is also saved
saveFig = @(name) print(gcf, fullfile(figDir, [name '.png']), '-dpng', '-r150');

%% 1) Mode and parameter tables
fprintf('Target BER %.0e -> Q = %.2f dB. Decisions use Q-estimated BER;\n', cfg.BERt, cfg.QdBt);
fprintf('counted BER only bounds the BER: 0 errors in %d bits -> BER < %.1e.\n\n', cfg.Nbits, 3/cfg.Nbits);
fprintf('%-10s %-5s %8s %8s %3s %10s\n', 'Mode', 'Fmt', 'Rb[Gb/s]', 'Rs[GBd]', 'M', 'RxBW[GHz]');
for m = 1:nM
    fprintf('%-10s %-5s %8.1f %8.1f %3d %10.2f\n', names{m}, modes(m).fmt, modes(m).Rb/1e9, ...
        modes(m).Rs/1e9, modes(m).M, cfg.rxBW*modes(m).Rs/1e9);
end
fprintf('\nLaunch %g dBm (same for all modes, field Ptx_dBm), ER %g dB, %g dB/km, D = %g ps/(nm km), connectors %g dB\n', ...
    cfg.Ptx_dBm, cfg.ER_dB, cfg.alpha, cfg.D, cfg.conn_dB);
fprintf('PIN R = %g A/W, Id = %g nA, RL = %g Ohm, Fn = %g dB, Bessel BW = %.2f*Rs, %d bits/block\n\n', ...
    cfg.R, cfg.Id*1e9, cfg.RL, cfg.Fn_dB, cfg.rxBW, cfg.Nbits);

%% 2) Block diagram and eye diagrams
figure('Color', 'w', 'Name', 'Block diagram', 'Position', [50 50 1000 400]);
axis([0 10 0 4]); axis off; hold on;
blk = {'PRBS-15', 'Transmitter', 'Fiber', 'PIN Rx + filter', 'Monitor'};
for i = 1:5
    rectangle('Position', [2*i-1.9 2.5 1.6 0.8]);
    text(2*i-1.1, 2.9, blk{i}, 'HorizontalAlignment', 'center');
    if i < 5, plot([2*i-0.3 2*i+0.1], [2.9 2.9], 'k-', 2*i+0.05, 2.9, 'k>'); end
end
rectangle('Position', [5.2 0.6 3.5 0.8]);
text(6.95, 1, 'Mode controller (inputs Q, P_{rx})', 'HorizontalAlignment', 'center');
plot([8.9 8.9 8.75], [2.5 1 1], 'k-', 8.75, 1, 'k<');      % monitor -> controller
plot([5.2 2.9 2.9], [1 1 2.45], 'k-', 2.9, 2.45, 'k^');    % feedback -> Tx
text(4.05, 0.75, 'mode for next block', 'HorizontalAlignment', 'center');
text(5, 3.7, 'Scenario: L(t), loss(t), noise(t)', 'HorizontalAlignment', 'center');
plot([5 5], [3.55 3.35], 'k-', 5, 3.35, 'kv');
title('Fig. 1: Block diagram of the adaptive link');
saveFig('fig01_block_diagram');

figure('Color', 'w', 'Name', 'Eye diagrams', 'Position', [50 50 1000 550]);
ch = struct('L', 40, 'alpha', cfg.alpha, 'D', cfg.D, 'loss', 0, 'noise', 0);
seg = 2*cfg.sps;
for m = 1:nM
    [r, I] = simulate_block(modes(m), ch, cfg, m);
    subplot(2, 3, m);
    plot((0:seg-1)/cfg.sps, reshape(I(1:seg*200), seg, []) * 1e6, 'b');
    xlabel('Time [symbols]'); ylabel('Current [\muA]'); grid on;
    title(sprintf('%s, 40 km, Q = %.1f', names{m}, r.Q));
end
saveFig('fig02_eye_diagrams');

%% 3) Mode characterization / feasibility (cached)
f = fullfile(cfg.resultsDir, 'model.mat');
if exist(f, 'file') == 2 && ~FORCE
    load(f, 'model');
end
if ~exist('model', 'var') || ~isfield(model, 'mapN')   % missing or old format
    clear model;
    disp('Characterizing modes ...');
    model = characterize_modes(modes, cfg);
    save(f, 'model');
end
figure('Color', 'w', 'Name', 'Q vs length');
plot(model.Lgrid, model.QdB, 'LineWidth', 1.3); hold on;
plot(model.Lgrid, cfg.QdBt*ones(size(model.Lgrid)), 'k--');
grid on; ylim([0 40]); xlabel('Fiber length [km]'); ylabel('Q [dB]');
legend([names, {'Target BER 1e-9'}], 'Location', 'northeast');
title('Fig. 3: Q vs fiber length per mode (nominal fiber)');
saveFig('fig03_Q_vs_length');

figure('Color', 'w', 'Name', 'Feasibility maps', 'Position', [50 50 1100 450]);
maps = {model.map, model.mapN};  yv = {model.mapLoss, model.mapNoise};
yl = {'Extra loss [dB]', 'Receiver noise increase [dB]'};
for s = 1:2
    subplot(1, 2, s);
    imagesc(model.mapL, yv{s}, maps{s}, [-0.5 nM+0.5]);
    set(gca, 'YDir', 'normal'); colormap([0.85 0.85 0.85; lines(nM)]);
    cb = colorbar;
    if exist('OCTAVE_VERSION', 'builtin')
        set(cb, 'YTick', 0:nM, 'YTickLabel', [{'none'}, names]);
    else
        set(cb, 'Ticks', 0:nM, 'TickLabels', [{'none'}, names]);   % R2014b+ syntax
    end
    xlabel('Fiber length [km]'); ylabel(yl{s});
end
subplot(1, 2, 1); title('Fig. 4a: Best mode vs length and loss');
subplot(1, 2, 2); title('Fig. 4b: Best mode vs length and noise');
saveFig('fig04_feasibility_map');

fprintf('Mode feasibility on the nominal fiber (Q and Q-estimated BER):\n');
fprintf('%-9s %9s %12s %12s %12s\n', 'Mode', 'Lmax[km]', 'BER@20km', 'BER@40km', 'BER@60km');
iL = [find(model.Lgrid == 20) find(model.Lgrid == 40) find(model.Lgrid == 60)];
for m = 1:nM
    fprintf('%-9s %9.1f %12.1e %12.1e %12.1e\n', names{m}, model.Lmax(m), model.BERq(iL, m));
end
fprintf('Best mode at 20 km vs receiver noise increase (Fig. 4b):\n');
for b = 1:numel(model.mapNoise)
    k = model.mapN(b, model.mapL == 20);
    if k == 0, nm = 'none'; else nm = names{k}; end
    fprintf('  +%2g dB noise: %s\n', model.mapNoise(b), nm);
end

%% 4) Scenarios and trace tables (cached)
scNames = {'TR1_ramp_up', 'TR2_loss_step', 'TR3_noise_burst', 'TR4_loss_drift', ...
           'TE1_ramp_down', 'TE2_combined', 'TE3_boundary', 'TE4_random_walk'};
f = fullfile(cfg.resultsDir, 'traces.mat');
if exist(f, 'file') == 2 && ~FORCE
    load(f, 'traces', 'scen');
else
    traces = cell(1, 8);  scen = cell(1, 8);
    for i = 1:8
        fprintf('Simulating %s ...\n', scNames{i});
        scen{i}   = make_scenario(scNames{i}, cfg);
        traces{i} = build_traces(scen{i}, modes, cfg);
    end
    save(f, 'traces', 'scen');
end
trTrain = traces(1:4);  trTest = traces(5:8);
fprintf('\nScenarios (TR = training, TE = test, seed = %d + 1000*id):\n', cfg.seed);
for i = 1:8, fprintf('  %-16s %s\n', scen{i}.name, scen{i}.desc); end

%% 5) Monitor uncertainty: Q spread and counted vs estimated BER
ch = struct('L', 60, 'alpha', cfg.alpha, 'D', cfg.D, 'loss', 0, 'noise', 0);
Qr = zeros(30, 1);
for i = 1:30
    r = simulate_block(modes(5), ch, cfg, 700 + i);
    Qr(i) = r.Q;
end
fprintf('\nMonitor: 10G NRZ at 60 km, 30 windows of %d bits: Q = %.2f +/- %.2f (1 std)\n', ...
    cfg.Nbits, mean(Qr), std(Qr));

Pv = -21:0.5:-15;  Bc = zeros(size(Pv));  Be = Bc;  ch.L = 0;
for i = 1:numel(Pv)
    ch.loss = cfg.Ptx_dBm - cfg.conn_dB - Pv(i);
    for j = 1:10
        r = simulate_block(modes(5), ch, cfg, 900 + 37*i + j);
        Bc(i) = Bc(i) + r.nErr/(10*cfg.Nbits);
        Be(i) = Be(i) + r.BERq/10;
    end
end
figure('Color', 'w', 'Name', 'Counted vs estimated BER');
semilogy(Pv, max(Bc, 1e-12), 'o-', Pv, Be, 's-', Pv, 3/(10*cfg.Nbits)*ones(size(Pv)), 'k--');
grid on; ylim([1e-12 1]); xlabel('Received power [dBm]'); ylabel('BER');
legend('Counted BER', 'Q-estimated BER', 'Counting floor 3/N', 'Location', 'southwest');
title('Fig. 5: 10G NRZ back-to-back, 81920 bits per point');
saveFig('fig05_counted_vs_estimated_BER');

%% 6) Controllers: rule-based baseline and PSO (training scenarios only)
xRule = cfg.rule;
obj = @(x) getfield(run_strategy(trTrain, 'adaptive', x, model, cfg), 'J');
seeds = [7 8 9];
f = fullfile(cfg.resultsDir, 'pso.mat');
if exist(f, 'file') == 2 && ~FORCE
    load(f, 'pso');                       % reuse the saved PSO runs
else
    pso = cell(1, 3);
    for s = 1:3
        pso{s} = pso_optimize(obj, cfg.lb, cfg.ub, xRule, cfg.pso, seeds(s));
    end
    save(f, 'pso');
end
fprintf('\nPSO (x = [Ms H Td w]), training scenarios only:\n');
for s = 1:3
    fprintf('  seed %d: J = %.4f, x = [%.2f %.2f %d %.2f], %d evaluations, %.1f s\n', seeds(s), ...
        pso{s}.f, pso{s}.x(1), pso{s}.x(2), round(pso{s}.x(3)), pso{s}.x(4), pso{s}.nEval, pso{s}.time);
end
[~, b] = min(cellfun(@(o) o.f, pso));
xPso = pso{b}.x;
tic; Jrule = obj(xRule); tRule = toc;
fprintf('  rule-based: J = %.4f (1 evaluation, %.2f s)\n', Jrule, tRule);
save(fullfile(cfg.resultsDir, 'controllers.mat'), 'xRule', 'xPso');

figure('Color', 'w', 'Name', 'PSO convergence'); hold on;
for s = 1:3, plot(pso{s}.hist, 'o-'); end
plot([1 cfg.pso.maxIt], [Jrule Jrule], 'k--'); grid on;
xlabel('Iteration'); ylabel('Best objective J');
legend('PSO seed 7', 'PSO seed 8', 'PSO seed 9', 'Rule-based', 'Location', 'northeast');
title('Fig. 6: PSO convergence (lower is better)');
saveFig('fig06_pso_convergence');

%% 7) Comparison: fixed / manual / adaptive (same scenarios, bits and seeds)
strat = {'fixed', 'fixed', 'manual', 'adaptive', 'adaptive', 'oracle'};
args  = {5, 2, 3, xRule, xPso, []};
lab   = {'Fixed 10G NRZ', 'Fixed 5G RZ', 'Manual (3 dB)', 'Adaptive rule', 'Adaptive PSO', 'Oracle (bound)'};
sets  = {trTrain, trTest};  setName = {'TRAINING', 'TEST (unseen)'};
G = zeros(4, 6);
for s = 1:2
    fprintf('\nComparison on %s scenarios:\n', setName{s});
    fprintf('%-15s %9s %9s %7s %5s %7s %9s\n', 'Strategy', 'Thr[Gb/s]', 'Good', 'Met[%]', 'Viol', 'Switch', 'CountErr');
    for j = 1:6
        S = run_strategy(sets{s}, strat{j}, args{j}, model, cfg);
        fprintf('%-15s %9.2f %9.2f %7.1f %5d %7d %9d\n', lab{j}, S.thr, S.good, 100*S.fracMet, ...
            S.nViol, S.nSwitch, S.nErr);
        if s == 2
            for i = 1:4, G(i, j) = mean(S.res{i}.good)/1e9; end
        end
    end
end
figure('Color', 'w', 'Name', 'Comparison', 'Position', [50 50 1000 450]);
bar(G); grid on; set(gca, 'XTickLabel', strrep(scNames(5:8), '_', ' '));
ylabel('Average goodput [Gb/s]'); legend(lab, 'Location', 'northeastoutside');
title('Fig. 7: Goodput per test scenario');
saveFig('fig07_comparison');

%% 8) Time series on every scenario (Fig. 8-15)
for i = 1:8
    a = run_strategy(traces{i}, 'adaptive', xPso, model, cfg);
    c = run_strategy(traces{i}, 'adaptive', xRule, model, cfg);
    d = run_strategy(traces{i}, 'fixed', 5, model, cfg);
    plot_run(scen{i}, {a.res{1}, c.res{1}, d.res{1}}, {'PSO', 'Rule', 'Fixed 10G'}, model, cfg, ...
        sprintf('Fig. %d: %s - %s', 7+i, scen{i}.name, scen{i}.desc));
    saveFig(sprintf('fig%02d_%s', 7+i, scen{i}.name));
end

%% 9) Increasing distance: where does the controller step down?
S = run_strategy(traces{1}, 'adaptive', xPso, model, cfg);
md = S.res{1}.mode;
fprintf('\nIncreasing distance (TR1, PSO): mode changes\n');
for k = find(diff(md) ~= 0)' + 1
    fprintf('  block %3d, L = %5.1f km: %-9s -> %s\n', k, scen{1}.L(k), names{md(k-1)}, names{md(k)});
end

%% 10) Loss step / noise burst: detection delay and BER during transition
fprintf('\nEvents: delay = blocks until a new mode is used (NaN = no switch needed)\n');
fprintf('%-16s %5s %-5s %5s %-9s %10s %4s\n', 'Scenario', 'Block', 'Ctrl', 'Delay', 'NewMode', 'MaxBER', 'Viol');
xs = {xRule, xPso};  cn = {'Rule', 'PSO'};
for i = [2 3 6]
    for c = 1:2
        S = run_strategy(traces{i}, 'adaptive', xs{c}, model, cfg);
        r = S.res{1};
        for e = scen{i}.events
            kLast = min(numel(r.mode), e + 30);
            dly = find(r.mode(e+1:kLast) ~= r.mode(e), 1);
            if isempty(dly), dly = NaN; kEnd = kLast; nm = '(stay)';
            else kEnd = e + dly - 1; nm = names{r.mode(e+dly)}; end
            fprintf('%-16s %5d %-5s %5g %-9s %10.1e %4d\n', scen{i}.name, e, cn{c}, dly, nm, ...
                max(r.BERq(e:kEnd)), sum(~r.met(e:kEnd)));
        end
    end
end

%% 11) Hysteresis and safety margin
xH = [1 1 3 0.8];                               % Ms = 1 dB, H = 1 dB, Td = 3
x0 = xH;  x0(2:3) = 0;                          % same, without hysteresis/dwell
a = run_strategy(traces{7}, 'adaptive', x0, model, cfg);
c = run_strategy(traces{7}, 'adaptive', xH, model, cfg);
fprintf('\nHysteresis (TE3, Ms = 1 dB): H = 0, Td = 0 -> %d switches (%.2f Gb/s, met %.1f %%)\n', ...
    a.nSwitch, a.good, 100*a.fracMet);
fprintf('                            H = 1, Td = 3 -> %d switches (%.2f Gb/s, met %.1f %%)\n', ...
    c.nSwitch, c.good, 100*c.fracMet);
plot_run(scen{7}, {a.res{1}, c.res{1}}, {'No hysteresis', 'With hysteresis'}, model, cfg, ...
    'Fig. 16: Hysteresis and dwell time stop ping-pong switching near a mode boundary');
saveFig('fig16_hysteresis');

MsV = 0:0.5:5;  gV = zeros(size(MsV));  vV = gV;
fprintf('\nSafety margin sweep (test set, other parameters = PSO):\n');
for q = 1:numel(MsV)
    x = xPso;  x(1) = MsV(q);
    S = run_strategy(trTest, 'adaptive', x, model, cfg);
    gV(q) = S.good;  vV(q) = 100*(1 - S.fracMet);
    fprintf('  Ms = %.1f dB: goodput %.2f Gb/s, violations %.2f %%, switches %d\n', MsV(q), gV(q), vV(q), S.nSwitch);
end
figure('Color', 'w', 'Name', 'Safety margin');
[ax, h1, h2] = plotyy(MsV, gV, MsV, vV);
set([h1 h2], 'Marker', 'o');
xlabel('Safety margin M_s [dB]'); ylabel(ax(1), 'Goodput [Gb/s]'); ylabel(ax(2), 'Violations [%]');
legend([h1 h2], 'Goodput', 'Violations', 'Location', 'best'); grid on;
title('Fig. 17: Throughput vs BER-violation risk (test set)');
saveFig('fig17_safety_margin');

%% 12) Algorithm comparison and generalization
fprintf('\n%-10s %-5s %9s %7s %7s %6s %8s\n', 'Controller', 'Set', 'Good', 'Met[%]', 'Switch', 'Evals', 'Time[s]');
ev = [1 pso{b}.nEval];  tm = [tRule pso{b}.time];  xc = {xRule, xPso};
for c = 1:2
    for s = 1:2
        S = run_strategy(sets{s}, 'adaptive', xc{c}, model, cfg);
        fprintf('%-10s %-5s %9.2f %7.1f %7d %6d %8.2f\n', cn{c}, setName{s}(1:4), S.good, ...
            100*S.fracMet, S.nSwitch, ev(c), tm(c));
    end
end
fprintf('\nFinal PSO controller: Ms = %.2f dB, H = %.2f dB, Td = %d blocks, w = %.2f\n', ...
    xPso(1), xPso(2), round(xPso(3)), xPso(4));
fprintf('Results saved in %s\n', cfg.resultsDir);
diary off;
