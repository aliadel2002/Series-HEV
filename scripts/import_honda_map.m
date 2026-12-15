function E = import_honda_map()
% Read the engine fuel map into data/honda_L15B7.mat.

root = fileparts(fileparts(mfilename('fullpath')));
src  = fullfile(root, 'data', 'inputs', 'engine_2016_Honda_L15B7_1L5_Tier2.txt');
txt  = fileread(src);
get  = @(field) parse_array(txt, field);

E.source         = '2016 Honda 1.5L L15B7 Engine Tier 2 Fuel - ALPHA Map Package, US EPA NVFEL, 2018';
E.displacement_L = get('displacement_L');
E.speed_radps    = get('fuel_map_speed_radps')';
E.torque_Nm      = get('fuel_map_torque_Nm');
E.fuel_gps       = get('fuel_map_gps');
E.ft_speed_radps = get('full_throttle_speed_radps');
E.ft_torque_Nm   = get('full_throttle_torque_Nm');
E.ct_speed_radps = get('closed_throttle_speed_radps');
E.ct_torque_Nm   = get('closed_throttle_torque_Nm');
E.idle_radps     = 65.973445725385659;
assert(isequal(size(E.fuel_gps), [numel(E.torque_Nm), numel(E.speed_radps)]), 'fuel map size mismatch');

save(fullfile(root, 'data', 'honda_L15B7.mat'), '-struct', 'E');
fprintf('Saved data/honda_L15B7.mat: %d torque x %d speed points, max torque %.0f N m\n', ...
    numel(E.torque_Nm), numel(E.speed_radps), max(E.ft_torque_Nm));
end

function v = parse_array(txt, field)
% Read one numeric array from the map file.
tok = regexp(txt, ['engine\.' field '\s*=\s*(\[.*?\]|[-0-9.eE+]+)\s*;'], 'tokens', 'once');
assert(~isempty(tok), 'Field %s not found', field);
v = str2num(tok{1});
end
