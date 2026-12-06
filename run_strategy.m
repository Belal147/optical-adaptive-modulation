function S = run_strategy(traces, strategy, arg, model, cfg)
%RUN_STRATEGY  Run one strategy over one or more trace tables.
%   strategy 'fixed'    arg = mode index
%            'manual'   arg = commissioning margin [dB]: modes tested once in
%                       block 1, the highest-rate mode with that margin is kept
%            'adaptive' arg = controller parameters [Ms H Td w]
%            'oracle'   best feasible mode per block (upper bound only)
%   S.res{i}: per-scenario mode, Rb, met, good, BERq, QdB, nErr, nSwitch
%   S.thr, S.good [Gb/s], S.fracMet, S.nViol, S.nSwitch, S.nErr, S.J (PSO cost)

if ~iscell(traces), traces = {traces}; end
Rb = model.Rb;
S.res = cell(1, numel(traces));
n = 0; good = 0; thr = 0; viol = 0; sw = 0; nerr = 0;

for i = 1:numel(traces)
    tr = traces{i};
    nB = size(tr.QdB, 1);
    mode = zeros(nB, 1);
    switch strategy
        case 'fixed'
            mode(:) = arg;
        case 'manual'
            q  = tr.QdB(1, :)';
            ok = find((q - cfg.QdBt)/2 >= arg);
            if isempty(ok), mode(:) = 1; else mode(:) = best_of(ok, Rb, q); end
        case 'adaptive'
            st.cur = 1; st.dwell = 0;          % start in the most robust mode
            for k = 1:nB
                mode(k) = st.cur;              % mode used in this block
                meas.QdB = tr.QdB(k, st.cur);
                meas.Prx = tr.Prx(k, st.cur);
                st = controller_step(meas, st, arg, model, cfg);   % next block
            end
        case 'oracle'
            for k = 1:nB
                ok = find(tr.met(k, :)');
                if isempty(ok)
                    [~, mode(k)] = max(tr.QdB(k, :));
                else
                    mode(k) = best_of(ok, Rb, tr.QdB(k, :)');
                end
            end
        otherwise
            error('Unknown strategy: %s', strategy);
    end
    idx = sub2ind(size(tr.QdB), (1:nB)', mode);
    r.mode    = mode;
    r.Rb      = Rb(mode);
    r.met     = tr.met(idx);
    r.good    = r.Rb .* r.met;          % goodput: 0 when BER target missed
    r.BERq    = tr.BERq(idx);
    r.QdB     = tr.QdB(idx);
    r.nErr    = tr.nErr(idx);
    r.nSwitch = sum(diff(mode) ~= 0);
    S.res{i}  = r;
    n = n + nB;  good = good + sum(r.good);  thr = thr + sum(r.Rb);
    viol = viol + sum(~r.met);  sw = sw + r.nSwitch;  nerr = nerr + sum(r.nErr);
end

S.thr     = thr/n/1e9;
S.good    = good/n/1e9;
S.fracMet = 1 - viol/n;
S.nViol   = viol;
S.nSwitch = sw;
S.nErr    = nerr;
V = viol/n;
S.J = -good/n/max(Rb) + cfg.wViol*V + cfg.wHard*max(0, V - cfg.violMax) + cfg.wSw*sw/n;
end

function m = best_of(c, Rb, score)
c = c(Rb(c) == max(Rb(c)));
[~, j] = max(score(c));
m = c(j);
end
