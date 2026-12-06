function plot_run(sc, runs, labels, model, cfg, ttl)
%PLOT_RUN  Channel, selected mode, goodput, BER and Q over time.
%   runs: cell of run_strategy results (S.res{i}), labels: cell of names
k  = (1:numel(sc.L))';
ls = {'-', '--', ':'};
figure('Color', 'w', 'Name', sc.name, 'Position', [50 50 900 850]);

subplot(5, 1, 1);
[ax, h1, h2] = plotyy(k, sc.L, k, [sc.loss sc.noise]);
set(ax, 'XLim', [1 numel(k)]);
ylabel(ax(1), 'L [km]');  ylabel(ax(2), 'Loss / noise [dB]');
legend([h1; h2], {'Fiber length', 'Extra loss', 'Noise increase'}, 'Location', 'best');
title(ttl, 'Interpreter', 'none');

for r = 1:numel(runs)
    subplot(5, 1, 2); hold on; stairs(k, runs{r}.mode, ls{r}, 'LineWidth', 1.3);
    subplot(5, 1, 3); hold on; stairs(k, runs{r}.good/1e9, ls{r}, 'LineWidth', 1.3);
    subplot(5, 1, 4); semilogy(k, max(runs{r}.BERq, 1e-20), ls{r}); hold on;
    subplot(5, 1, 5); hold on; plot(k, runs{r}.QdB, ls{r});
end

subplot(5, 1, 2); grid on; xlim([1 numel(k)]); ylabel('Mode'); legend(labels, 'Location', 'best');
set(gca, 'YTick', 1:numel(model.names), 'YTickLabel', model.names, 'YLim', [0.5 numel(model.names)+0.5]);
subplot(5, 1, 3); grid on; xlim([1 numel(k)]); ylabel('Goodput [Gb/s]'); legend(labels, 'Location', 'best');
subplot(5, 1, 4); semilogy(k, cfg.BERt*ones(size(k)), 'k--'); grid on; xlim([1 numel(k)]);
set(gca, 'YLim', [1e-20 1], 'YTick', 10.^(-20:5:0));
ylabel('BER (Q-est.)'); legend([labels, {'Target'}], 'Location', 'best');
subplot(5, 1, 5); plot(k, cfg.QdBt*ones(size(k)), 'k--'); grid on; xlim([1 numel(k)]);
ylabel('Q [dB]'); xlabel('Block (time)'); legend([labels, {'Target'}], 'Location', 'best');
end
