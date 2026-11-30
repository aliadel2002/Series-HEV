load_system('ee_lib');
L = {'ee_lib/Semiconductors &\nConverters/Converters/Converter\n(Three-Phase)', ...
     'ee_lib/Semiconductors &\nConverters/Converters/Average-Value\nInverter\n(Three-Phase)', ...
     'ee_lib/Electromechanical/Permanent Magnet/PMSM', ...
     'ee_lib/Sources/Battery\n(Table-Based)', ...
     'ee_lib/Semiconductors &\nConverters/Converters/Rectifier\n(Three-Phase)', ...
     'ee_lib/Electromechanical/Motor & Drive\n(System Level)'};
for k=1:numel(L)
  b = sprintf(L{k});
  fprintf('==== %s\n', strrep(b, newline, ' '));
  dp = get_param(b,'DialogParameters'); f = fieldnames(dp);
  for i=1:numel(f)
     v = get_param(b,f{i}); if ~ischar(v), v = '?'; end
     fprintf('  %-28s = %s\n', f{i}, v(1:min(end,60)));
  end
  ph = get_param(b,'PortHandles'); fprintf('  ports: L%d R%d In%d Out%d\n', numel(ph.LConn), numel(ph.RConn), numel(ph.Inport), numel(ph.Outport));
end
