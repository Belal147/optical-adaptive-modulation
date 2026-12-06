# Adaptive Modulation and Bit-Rate Selection for a Fiber Link

Optical Communication – Project 2 (Fall 2026/2027), Higher Canadian Institute for Engineering at New Cairo.

A MATLAB simulation of a single-channel IM/DD fiber link that **selects its own modulation format and bit rate** from measured link quality. After every 8192-bit block a monitor measures BER, Q-factor and received power, and a controller picks the fastest mode predicted to meet **BER = 1e-9** for the next block. The controller is a rule-based design tuned with **Particle Swarm Optimisation (PSO)**.

**Team:** Belal Zakaria (202206404) · Ahmed Ehab (202206410) · Mohamed Kamel (202006279) · Eyad Mohamed (202206922)

## Features
- 6 modes: 2.5G RZ, 5G RZ, 5G NRZ, 10G RZ, 10G NRZ, 20G PAM4
- Physical link: PRBS-15, chirp-free MZM (ER 12 dB), SSMF loss + chromatic dispersion, PIN receiver with shot + thermal noise, 4th-order Bessel filter at 0.75 × symbol rate
- Monitor: counted BER, Q-factor, Q-estimated BER, received power
- Controller: inputs Q and P_rx; parameters safety margin, hysteresis, dwell time, correction weight
- PSO tuning on training scenarios, evaluation on unseen test scenarios
- Fixed / manual / adaptive / oracle comparison on identical scenarios, bits and seeds
- Live demo GUI with sliders for fiber length, loss and noise
- Runs on **MATLAB R2015a or newer, no toolboxes**

## How to run
```matlab
main_project2   % all experiments; output in results/ (first run takes a few minutes)
live_demo       % live demonstration
```
Results: `results/results_summary.txt` (all tables) and `results/figures/*.png` (all figures).
Set `FORCE = true` in `main_project2.m` after changing `config_link.m`.

## Files
| File | Purpose |
|---|---|
| `config_link.m` | parameters, limits, target BER, mode table |
| `simulate_block.m` | one block: PRBS → Tx → fiber → PIN Rx → monitor |
| `make_scenario.m` | 8 repeatable channel scenarios (4 training, 4 test) |
| `characterize_modes.m` | Q/BER vs length, maximum reach, feasibility maps |
| `build_traces.m` | every block simulated in every mode with the same seed |
| `controller_step.m` | mode controller (prediction + rules) |
| `run_strategy.m` | fixed / manual / adaptive / oracle strategies, statistics, PSO objective |
| `pso_optimize.m` | particle swarm optimisation |
| `plot_run.m` | time plots of mode, goodput, BER and Q |
| `main_project2.m` | runs all experiments |
| `live_demo.m` | live GUI demo |
| `docs/` | technical report and study guides |

## Key results (unseen test scenarios)
| Strategy | Goodput [Gb/s] | Blocks meeting BER 1e-9 |
|---|---|---|
| Fixed 10G NRZ | 8.68 | 86.8 % |
| Manual (3 dB margin) | 5.00 | 100 % |
| Adaptive, rule-based | 6.75 | 100 % |
| **Adaptive, PSO-tuned** | **10.65** | **99.5 %** |
| Oracle (upper bound) | 11.22 | 100 % |

Maximum reach at BER 1e-9 (3 dBm launch, 0.22 dB/km, 17 ps/(nm·km)): 2.5G RZ 102.5 km · 5G RZ 92.5 km · 5G NRZ 87.5 km · 10G RZ 57.5 km · 10G NRZ 70 km · 20G PAM4 40 km.

## Assumptions
Single channel, no optical amplifier, linear fiber (no nonlinearity or PMD), Gaussian noise, ideal clock recovery, known PRBS pattern for error counting. See `docs/` for the full report.
