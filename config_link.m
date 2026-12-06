function [cfg, modes] = config_link()
%CONFIG_LINK  All parameters and the mode table (defined BEFORE any run).

% Physical constants
cfg.c  = 299792458;          % speed of light [m/s]
cfg.q  = 1.602e-19;          % electron charge [C]
cfg.kB = 1.381e-23;          % Boltzmann constant [J/K]

% Transmitter (same average launch power for all modes)
cfg.lambda  = 1550e-9;       % wavelength [m]
cfg.Ptx_dBm = 3;             % default average launch power [dBm]
cfg.ER_dB   = 12;            % extinction ratio [dB]
cfg.sps     = 8;             % samples per symbol

% Fiber (SSMF)
cfg.alpha   = 0.22;          % attenuation [dB/km]
cfg.D       = 17;            % dispersion [ps/(nm km)]
cfg.conn_dB = 2;             % connector loss [dB]

% PIN receiver
cfg.R     = 0.8;             % responsivity [A/W]
cfg.Id    = 5e-9;            % dark current [A]
cfg.RL    = 50;              % load resistance [Ohm]
cfg.T     = 300;             % temperature [K]
cfg.Fn_dB = 3;               % amplifier noise figure [dB]
cfg.rxBW  = 0.75;            % Bessel filter 3-dB bandwidth = rxBW * Rs

% Monitoring
cfg.Nbits = 2^13;            % bits per block (measurement window)
cfg.BERt  = 1e-9;            % target BER
cfg.QdBt  = 20*log10(sqrt(2)*erfcinv(2*cfg.BERt));   % target Q = 15.56 dB

% Scenarios
cfg.nBlocks = 150;           % blocks per scenario
cfg.seed    = 2026;          % master seed

% Controller parameters p = [Ms H Td w] and their limits
%   Ms safety margin [dB], H hysteresis [dB], Td dwell time [blocks],
%   w weight of the measured Q correction [0..1]
cfg.lb   = [0 0 0  0];
cfg.ub   = [6 4 10 1];
cfg.rule = [2 1 3  0.8];     % hand-tuned rule-based baseline

% PSO objective: J = -goodput/20G + wViol*V + wHard*max(0,V-violMax) + wSw*switches/block
cfg.wViol = 10;  cfg.violMax = 0.01;  cfg.wHard = 20;  cfg.wSw = 2;
cfg.pso = struct('nP', 20, 'maxIt', 40, 'stall', 10, 'c1', 1.5, 'c2', 1.5, 'w', [0.9 0.4]);

% Output folder next to this file
cfg.resultsDir = fullfile(fileparts(mfilename('fullpath')), 'results');

% Mode table (sorted by throughput)
names = {'2.5G RZ', '5G RZ', '5G NRZ', '10G RZ', '10G NRZ', '20G PAM4'};
fmt   = {'RZ',      'RZ',    'NRZ',    'RZ',     'NRZ',     'PAM4'};
Rb    = [2.5e9       5e9      5e9       10e9      10e9       20e9];
M     = [2           2        2         2         2          4];
Ptx   = cfg.Ptx_dBm * ones(1, numel(Rb));   % launch power per mode [dBm] (selectable;
                                            % equal for a fair comparison)
modes = struct('name', names, 'fmt', fmt, 'Rb', num2cell(Rb), 'M', num2cell(M), ...
               'Rs', num2cell(Rb ./ log2(M)), 'Ptx_dBm', num2cell(Ptx));
end
