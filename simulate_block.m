function [m, I] = simulate_block(mode, ch, cfg, seed)
%SIMULATE_BLOCK  One measurement block: PRBS -> Tx -> fiber -> Rx -> monitor.
%   ch fields: L [km], alpha [dB/km], D [ps/(nm km)], loss [dB extra], noise [dB]
%   m fields : Q, QdB, BERq (Q-estimated), nErr (counted), BERub, Prx [dBm]
%   The seed fixes the data and the noise, so the block is repeatable.

rng(seed, 'twister');
bits = prbs15(cfg.Nbits, randi(2^15-1) - 1);
[E, lev, fs] = transmitter(bits, mode, cfg);
[E, Prx]     = fiber(E, fs, ch, cfg);
I            = receiver(E, fs, mode.Rs, ch, cfg);
m            = monitor(I, lev, bits, mode.M, cfg.sps);
m.Prx        = Prx;
end

% ---------------------------------------------------------------------------
function bits = prbs15(n, offset)
% PRBS-15 (x^15 + x^14 + 1), n bits starting at 'offset'
persistent seq
if isempty(seq)
    reg = ones(1, 15);
    seq = zeros(2^15-1, 1);
    for k = 1:numel(seq)
        seq(k) = reg(15);
        reg = [xor(reg(15), reg(14)) reg(1:14)];
    end
end
bits = seq(mod(offset + (0:n-1)', numel(seq)) + 1);
end

% ---------------------------------------------------------------------------
function [E, lev, fs] = transmitter(bits, mode, cfg)
% P(t) = P0 + (P1-P0)*a(t), P1 = 2Pavg*ER/(ER+1), P0 = 2Pavg/(ER+1)
% a(t): level waveform through a Gaussian Tx filter (B = 0.8 Rs)
% RZ: raised-cosine carver, 50 % duty, average power kept
% E = sqrt(P): chirp-free external modulator
sps = cfg.sps;
fs  = sps * mode.Rs;
if mode.M == 2
    lev = bits;
else                                   % PAM4 Gray: 00->0 01->1 11->2 10->3
    b   = reshape(bits, 2, [])';
    g   = [0 1 3 2];
    lev = g(2*b(:,1) + b(:,2) + 1)';
end
a = kron(lev / (mode.M - 1), ones(sps, 1));
f = faxis(numel(a), fs);
a = real(ifft(fft(a) .* exp(-log(2)/2 * (f / (0.8*mode.Rs)).^2)));
Pavg = 1e-3 * 10^(mode.Ptx_dBm/10);   % launch power of the selected mode
ER   = 10^(cfg.ER_dB/10);
P    = 2*Pavg/(ER+1) * (1 + (ER-1)*a);
if strcmp(mode.fmt, 'RZ')
    t = ((0:sps-1)' + 0.5)/sps - 0.5;  % time inside one symbol
    c = 0.5 * (1 + cos(2*pi*t));       % FWHM = T/2
    P = P .* repmat(c / mean(c), numel(lev), 1);
end
E = sqrt(max(P, 0));
end

% ---------------------------------------------------------------------------
function [E, Prx_dBm] = fiber(E, fs, ch, cfg)
% Loss A = alpha*L + connectors + extra loss
% Dispersion H(w) = exp(j*beta2/2*w^2*L), beta2 = -D*lambda^2/(2*pi*c)
% (nonlinearity and PMD are not modelled)
lossdB = ch.alpha*ch.L + cfg.conn_dB + ch.loss;
beta2  = -ch.D*1e-6 * cfg.lambda^2 / (2*pi*cfg.c);
w      = 2*pi*faxis(numel(E), fs);
E      = ifft(fft(E) .* exp(1j*beta2/2*w.^2*ch.L*1e3)) * 10^(-lossdB/20);
Prx_dBm = 10*log10(mean(abs(E).^2) / 1e-3);
end

% ---------------------------------------------------------------------------
function I = receiver(E, fs, Rs, ch, cfg)
% I = R|E|^2 + Id + noise, then 4th-order Bessel filter (f3dB = rxBW*Rs)
% thermal PSD 4kT*Fn/RL (x noise increase), shot PSD 2qI  [A^2/Hz]
% white noise with PSD S at rate fs has variance S*fs/2 per sample
I   = cfg.R*abs(E).^2 + cfg.Id;
Sth = 4*cfg.kB*cfg.T*10^(cfg.Fn_dB/10)/cfg.RL * 10^(ch.noise/10);
I   = I + sqrt((Sth + 2*cfg.q*I) * fs/2) .* randn(size(I));
s   = 1j*2.1139*faxis(numel(I), fs) / (cfg.rxBW*Rs);
H   = 105 ./ (s.^4 + 10*s.^3 + 45*s.^2 + 105*s + 105);
I   = real(ifft(fft(I) .* H));
end

% ---------------------------------------------------------------------------
function m = monitor(I, lev, bits, M, sps)
% Best sampling phase (ideal clock recovery), then per eye i:
%   th_i = (mu_i*s_i+1 + mu_i+1*s_i)/(s_i + s_i+1),  Q_i = (mu_i+1 - mu_i)/(s_i + s_i+1)
% Q = min Q_i ; BER_Q from Gaussian tails ; counted BER from decisions
X = reshape(I, sps, []);
best = -Inf;
for p = 1:sps
    for sh = -1:1
        x = circshift(X(p, :)', -sh, 1);
        [Q, th, ber] = eye_stats(x, lev, M);
        if Q > best
            best = Q; xb = x; thb = th; berb = ber;
        end
    end
end
dec = zeros(size(xb));
for i = 1:M-1
    dec = dec + (xb > thb(i));
end
if M == 2
    bitsHat = dec;
else
    gray = [0 0; 0 1; 1 1; 1 0];
    bitsHat = reshape(gray(dec+1, :)', [], 1);
end
m.Q     = best;
m.QdB   = 20*log10(max(best, 1e-3));
m.BERq  = berb;
m.nErr  = sum(bitsHat ~= bits);
m.BERub = max(m.nErr + 2*sqrt(m.nErr), 3) / numel(bits);   % 95 % upper bound
end

function [Q, th, ber] = eye_stats(x, lev, M)
mu = zeros(1, M); sg = mu;
for i = 1:M
    v = x(lev == i-1);
    mu(i) = mean(v);
    sg(i) = max(std(v), 1e-12);
end
lo = 1:M-1; hi = 2:M;
th  = (mu(lo).*sg(hi) + mu(hi).*sg(lo)) ./ (sg(lo) + sg(hi));
Q   = min((mu(hi) - mu(lo)) ./ (sg(lo) + sg(hi)));
ber = sum(qf((th - mu(lo))./sg(lo)) + qf((mu(hi) - th)./sg(hi))) / (M*log2(M));
end

function y = qf(x)
y = 0.5*erfc(x/sqrt(2));
end

function f = faxis(N, fs)
f = [0:ceil(N/2)-1, -floor(N/2):-1]' * fs / N;
end
