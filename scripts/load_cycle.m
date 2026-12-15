function [cyc, t_end] = load_cycle(name)
% Read a drive cycle from data/.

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
