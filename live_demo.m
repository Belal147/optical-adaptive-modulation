function live_demo()
%LIVE_DEMO  Live demonstration: change the channel with the sliders and
%   watch the controller switch mode. Close the window to stop.
%   Run main_project2 first (it saves results/model.mat and controllers.mat).

[cfg, modes] = config_link();
names = {modes.name};
f = fullfile(cfg.resultsDir, 'model.mat');
if exist(f, 'file') == 2
    load(f, 'model');
end
if ~exist('model', 'var') || ~isfield(model, 'Ptx')    % missing or old format
    disp('No saved model - characterizing modes (about 1 min) ...');
    model = characterize_modes(modes, cfg);
end
xPso = cfg.rule;
f = fullfile(cfg.resultsDir, 'controllers.mat');
if exist(f, 'file') == 2, load(f, 'xPso'); end

fig = figure('Name', 'Adaptive fiber link - live demo', 'Color', 'w', 'Position', [80 80 1100 650]);
sL = add_slider('Fiber length [km]', 0.86, 0, 120, 30);
sX = add_slider('Extra loss [dB]',   0.74, 0, 15, 0);
sN = add_slider('Noise increase [dB]', 0.62, 0, 15, 0);
uicontrol('Style', 'text', 'Units', 'normalized', 'Position', [0.70 0.54 0.25 0.04], ...
    'String', 'Controller', 'BackgroundColor', 'w');
pC = uicontrol('Style', 'popupmenu', 'Units', 'normalized', 'Position', [0.70 0.49 0.25 0.05], ...
    'String', [{'Adaptive (PSO)', 'Adaptive (rule)'}, strcat({'Fixed '}, names)]);
tI = uicontrol('Style', 'text', 'Units', 'normalized', 'Position', [0.70 0.08 0.25 0.36], ...
    'BackgroundColor', [0.95 0.95 0.95], 'HorizontalAlignment', 'left');

N = 100;  hm = nan(N, 1);  hq = hm;  hg = hm;
a1 = axes('Position', [0.08 0.72 0.55 0.23]);
p1 = stairs(a1, 1:N, hm, 'LineWidth', 2);
set(a1, 'YTick', 1:numel(names), 'YTickLabel', names, 'YLim', [0.5 numel(names)+0.5], 'XLim', [1 N]);
grid(a1, 'on'); title(a1, 'Selected mode');
a2 = axes('Position', [0.08 0.41 0.55 0.23]);
p2 = plot(a2, 1:N, hq, 'o-', [1 N], cfg.QdBt*[1 1], 'k--');
set(a2, 'XLim', [1 N], 'YLim', [0 40]); grid(a2, 'on'); ylabel(a2, 'Q [dB]');
legend(a2, 'Measured Q', 'Target', 'Location', 'northwest');
a3 = axes('Position', [0.08 0.10 0.55 0.23]);
p3 = stairs(a3, 1:N, hg, 'LineWidth', 2);
set(a3, 'XLim', [1 N], 'YLim', [0 22]); grid(a3, 'on');
ylabel(a3, 'Goodput [Gb/s]'); xlabel(a3, 'Block (newest on the right)');

st.cur = 1;  st.dwell = 0;  k = 0;
while ishandle(fig)
    try
        k = k + 1;
        ch = struct('L', get(sL, 'Value'), 'alpha', cfg.alpha, 'D', cfg.D, ...
                    'loss', get(sX, 'Value'), 'noise', get(sN, 'Value'));
        sel = get(pC, 'Value');
        if sel > 2, st.cur = sel - 2; end           % fixed mode chosen
        cur = st.cur;
        m = simulate_block(modes(cur), ch, cfg, 50000 + k);
        met = m.BERq <= cfg.BERt;
        if sel == 1, st = controller_step(m, st, xPso, model, cfg); end
        if sel == 2, st = controller_step(m, st, cfg.rule, model, cfg); end
        hm = [hm(2:end); cur];  hq = [hq(2:end); m.QdB];  hg = [hg(2:end); met*modes(cur).Rb/1e9];
        set(p1, 'YData', hm);  set(p2(1), 'YData', hq);  set(p3, 'YData', hg);
        set(tI, 'String', {sprintf('Block %d', k), ...
            sprintf('L = %.0f km, loss +%.1f dB, noise +%.1f dB', ch.L, ch.loss, ch.noise), ...
            sprintf('Mode now: %s', names{cur}), sprintf('Next mode: %s', names{st.cur}), ...
            sprintf('Prx = %.1f dBm,  Q = %.1f dB', m.Prx, m.QdB), ...
            sprintf('BER (Q-est.) = %.1e', m.BERq), sprintf('Target met: %d', met)});
        drawnow;
        pause(0.05);
    catch err
        if ishandle(fig), rethrow(err); end        % real error
        break;                                      % window was closed
    end
end
end

function s = add_slider(label, y, lo, hi, v)
uicontrol('Style', 'text', 'Units', 'normalized', 'Position', [0.70 y+0.04 0.25 0.04], ...
    'String', label, 'BackgroundColor', 'w');
s = uicontrol('Style', 'slider', 'Units', 'normalized', 'Position', [0.70 y 0.25 0.04], ...
    'Min', lo, 'Max', hi, 'Value', v);
end
