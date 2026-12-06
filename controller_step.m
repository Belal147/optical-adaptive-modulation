function st = controller_step(meas, st, p, model, cfg)
%CONTROLLER_STEP  Choose the mode for the NEXT block.
%   meas.QdB, meas.Prx : measured in the current mode st.cur (2 inputs)
%   st.dwell           : blocks since the last switch
%   p = [Ms H Td w]    : safety margin [dB], hysteresis [dB], dwell [blocks],
%                        weight of the measured-Q correction
%
%   Prediction (margins in optical dB; 1 dB optical = 2 dB of 20log10 Q):
%     L_est   = (Ptx - conn - Prx) / alpha      equivalent length (extra
%                                                loss -> pessimistic = safe)
%     Qtab_m  = Q of mode m at L_est from the characterization table
%     margin_m = (Qtab_m - Qt)/2 + w*(Q_meas - Qtab_cur)/2
%     margin_cur = (Q_meas - Qt)/2               (measured directly)
%   Rules:
%     margin_cur < Ms         -> step DOWN now to the highest-rate mode with margin >= Ms
%     dwell >= Td             -> step UP to the highest-rate mode with margin >= Ms + H
%     otherwise               -> stay

Ms = p(1); H = p(2); Td = round(p(3)); w = p(4);
cur = st.cur;
Rb  = model.Rb;

Lest = (model.Ptx(cur) - cfg.conn_dB - meas.Prx) / cfg.alpha;
Lest = min(max(Lest, 0), model.Lgrid(end));
Qtab = interp1(model.Lgrid, model.QdB, Lest)';
margin = (Qtab - cfg.QdBt)/2 + w*(meas.QdB - Qtab(cur))/2;
margin(cur) = (meas.QdB - cfg.QdBt)/2;

next = cur;
if margin(cur) < Ms
    c = find(margin >= Ms);
    c = c(c ~= cur);
    if isempty(c)
        [~, next] = max(margin);
    else
        next = best_of(c, Rb, margin);
    end
elseif st.dwell >= Td
    c = find(Rb > Rb(cur) & margin >= Ms + H);
    if ~isempty(c)
        next = best_of(c, Rb, margin);
    end
end

if next == cur
    st.dwell = st.dwell + 1;
else
    st.dwell = 0;
end
st.cur = next;
end

function m = best_of(c, Rb, score)
% highest bit rate; between equal bit rates the larger score
c = c(Rb(c) == max(Rb(c)));
[~, j] = max(score(c));
m = c(j);
end
