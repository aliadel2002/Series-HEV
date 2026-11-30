function [cyc, t_end] = load_cycle(name)
%LOAD_CYCLE  Read a drive cycle from final-project/data.
%   [cyc, t_end] = load_cycle('UDDS' | 'HWFET')
%   cyc   - N-by-2 matrix [time (s), speed (mph)], 1 Hz EPA trace
%   t_end - last time point (UDDS 1369 s, HWFET 765 s)

dataDir = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data');
switch upper(name)
    case 'UDDS',  f = 'udds.csv';
    case 'HWFET', f = 'hwfet.csv';
    otherwise, error('load_cycle:unknown', 'Unknown cycle "%s" (use UDDS or HWFET).', name);
end
cyc   = readmatrix(fullfile(dataDir, f), 'NumHeaderLines', 1);
cyc   = cyc(:, 1:2);
t_end = cyc(end, 1);
end
