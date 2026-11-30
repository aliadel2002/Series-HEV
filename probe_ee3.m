disp(enumeration('ee.enum.converters.fidelity'))
disp(enumeration('ee.enum.converters.switchingdevice'))
disp(enumeration('ee.enum.threePhasePort'))
d = dir(fullfile(matlabroot,'toolbox','physmod','elec','**','*.slx'));
n = {d.name}; disp(n(~contains(n,{'_example','ee_','ssc_'}) | contains(n,'lib'))');
