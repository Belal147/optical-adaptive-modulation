function sc = make_scenario(name, cfg)
%MAKE_SCENARIO  Repeatable channel scenario (fixed seed per scenario).
%   Per-block columns: L [km], alpha [dB/km], D [ps/(nm km)], loss [dB], noise [dB]
%   TRAIN: TR1 ramp up, TR2 loss step, TR3 noise burst, TR4 loss drift
%   TEST : TE1 ramp down, TE2 combined, TE3 boundary dither, TE4 random walk

list = {'TR1_ramp_up', 'TR2_loss_step', 'TR3_noise_burst', 'TR4_loss_drift', ...
        'TE1_ramp_down', 'TE2_combined', 'TE3_boundary', 'TE4_random_walk'};
id = find(strcmp(list, name));
n  = cfg.nBlocks;
k  = (1:n)';
rng(cfg.seed + 1000*id, 'twister');

sc.name   = name;
sc.L      = zeros(n, 1);
sc.alpha  = cfg.alpha * ones(n, 1);
sc.D      = cfg.D * ones(n, 1);
sc.loss   = zeros(n, 1);
sc.noise  = zeros(n, 1);
sc.events = [];

switch name
    case 'TR1_ramp_up'
        sc.L    = linspace(20, 100, n)';
        sc.loss = 0.2*randn(n, 1);
        sc.desc = 'Fiber length 20->100 km, 0.2 dB loss jitter';
    case 'TR2_loss_step'
        sc.L(:) = 30;
        sc.loss = 8*(k >= 50 & k < 110) + 0.2*randn(n, 1);
        sc.events = [50 110];
        sc.desc = 'L = 30 km, +8 dB loss step during blocks 50-109';
    case 'TR3_noise_burst'
        sc.L(:)  = 55;
        sc.noise = 10*(k >= 60 & k < 100);
        sc.loss  = 0.2*randn(n, 1);
        sc.events = [60 100];
        sc.desc = 'L = 55 km, receiver noise +10 dB during blocks 60-99';
    case 'TR4_loss_drift'
        sc.L(:) = 62;
        sc.loss = 2 - 2*cos(2*pi*k/n) + 0.6*randn(n, 1);
        sc.desc = 'L = 62 km, slow 0-4 dB loss drift + 0.6 dB jitter';
    case 'TE1_ramp_down'
        sc.L     = linspace(105, 25, n)';
        sc.D(:)  = 16.5;
        sc.alpha(:) = 0.21;
        sc.loss  = 0.2*randn(n, 1);
        sc.desc = 'Fiber length 105->25 km, D = 16.5, alpha = 0.21';
    case 'TE2_combined'
        sc.L(:)  = 38;
        sc.loss  = 4*(k >= 40 & k < 90) + 0.2*randn(n, 1);
        sc.noise = 9*(k >= 105 & k < 125);
        sc.events = [40 90 105 125];
        sc.desc = 'L = 38 km, +4 dB loss 40-89, noise +9 dB 105-124';
    case 'TE3_boundary'
        sc.L(:) = 60;
        sc.loss = 1.5 + 1.5*sin(2*pi*k/20) + 0.4*randn(n, 1);
        sc.desc = 'L = 60 km, 0-3 dB loss dither (period 20) + 0.4 dB jitter';
    case 'TE4_random_walk'
        sc.L(:) = 50;
        rw = cumsum(0.4*randn(n, 1));
        rw = rw - min(rw);
        sc.loss = 8*rw/max(rw);
        sc.desc = 'L = 50 km, random-walk extra loss 0-8 dB';
    otherwise
        error('Unknown scenario: %s', name);
end
sc.loss = max(sc.loss, 0);                       % no negative extra loss
sc.seed = cfg.seed*100 + id*100000 + 10*k;       % per-block seed
end
