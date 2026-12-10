function configurar_IEEE13_ONS(horaEscolhida, cenario)
% CONFIGURAR_IEEE13_ONS Configura as dez cargas e a FV para um horario.
% MATLAB R2021b. Uso: configurar_IEEE13_ONS(12, 'nuvem')
% Cenarios: 'nuvem', 'constante', 'semFV'. Nao executa a simulacao.
% Coloque este arquivo, curvas_ONS_12092026.m e o SLX original na mesma pasta.
% Cria uma copia IEEE13_ONS.slx na primeira chamada. Chamadas seguintes
% reutilizam essa copia e reaplicam os valores originais: nao acumula fatores.
% O consumo PQ, I ou Z e preservado; o fator escala as potencias nominais.
% Para I/Z, a potencia efetiva tambem depende da tensao da rede.
% Os bancos de capacitores 611 Z e 675 Yg Z nao sao escalados.
if nargin < 1, horaEscolhida = 12; end
if nargin < 2, cenario = 'nuvem'; end
validateattributes(horaEscolhida, {'numeric'}, ...
    {'scalar','integer','>=',0,'<=',23});
cenario = validatestring(cenario, {'nuvem','constante','semFV'});
pasta = fileparts(mfilename('fullpath'));
arquivoCurvas = fullfile(pasta,'curvas_ONS_12092026.m');
arquivoOriginal = fullfile(pasta,'IEEE13_Node_Test_Feeder.slx');
arquivoCopia = fullfile(pasta,'IEEE13_ONS.slx');
assert(isfile(arquivoCurvas),'Coloque curvas_ONS_12092026.m nesta pasta.');
assert(isfile(arquivoOriginal),'Coloque IEEE13_Node_Test_Feeder.slx nesta pasta.');
% O script das curvas tem clear; execute-o no base workspace, preservando
% os argumentos desta funcao. O script usa SE por padrao.
caminhoEscapado = strrep(arquivoCurvas, char(39), [char(39) char(39)]);
evalin('base', ['run(' char(39) caminhoEscapado char(39) ');']);
horas = evalin('base','hora');
k = evalin('base','kCarga');
pfv = evalin('base','Pfv_kW');
idx = find(horas == horaEscolhida);
assert(numel(idx)==1,'Horario nao encontrado nas curvas.');
kHora = k(idx);
P0 = pfv(idx)*1000;
assert(isfinite(kHora) && kHora > 0 && isfinite(P0), ...
    'Perfil de carga ou geracao invalido.');
if strcmp(cenario,'nuvem') && P0 <= 0
    error('Nao ha FV nesse horario. Escolha uma hora com geracao solar.');
end
assignin('base','kCargaHora',kHora);
t = [0;30;60;120;150;180];
switch cenario
    case 'nuvem', fator = [1;1;0.2;0.2;1;1];
    case 'constante', fator = ones(6,1);
    case 'semFV', fator = zeros(6,1);
end
perfil = [t -P0*fator zeros(6,1)];
assignin('base','perfilFV',perfil);
% A inicializacao original do feeder exige power_13NodeTestFeeder_init.
assert(exist('power_13NodeTestFeeder_init','file')~=0, ...
    'Inicializacao do exemplo IEEE13 nao encontrada no MATLAB path.');
if ~isfile(arquivoCopia)
    copyfile(arquivoOriginal,arquivoCopia);
end
mdl = 'IEEE13_ONS';
load_system(arquivoCopia);
% Recria os dados das linhas mesmo quando o modelo ja esta carregado.
% O PreLoadFcn nao executa novamente nessa situacao.
evalin('base','power_13NodeTestFeeder_init;');
% Mantem o perfil do ensaio e o fator escolhidos apos a inicializacao.
assignin('base','kCargaHora',kHora);
assignin('base','perfilFV',perfil);
% Valide todos os alvos antes de modificar os parametros.
nomes = {
    [newline '634 Yg PQ '];
    '611 I';
    '632 Yg PQ';
    '646_Z';
    '652  Z ';
    '671 D PQ';
    '671 Yg PQ';
    '675 Yg PQ';
    '692 D I';
    'PQ';
};
for i=1:numel(nomes)
    get_param([mdl '/' nomes{i}],'Handle');
end
% Potencias extraidas do SLX enviado. Nao usar os parametros ja escalados
% como base de uma nova chamada.
bloco = [mdl '/' nomes{1}];
set_param(bloco,'Pabc',mat2str(([160 120 120]*1e3)*kHora,15));
set_param(bloco,'QLabc',mat2str(([110 90 90]*1e3)*kHora,15));
set_param(bloco,'QCabc',mat2str(([0 0 0])*kHora,15));
bloco = [mdl '/' nomes{2}];
set_param(bloco,'ActivePower',mat2str((170e3)*kHora,15));
set_param(bloco,'InductivePower',mat2str((80e3)*kHora,15));
set_param(bloco,'CapacitivePower',mat2str((0)*kHora,15));
bloco = [mdl '/' nomes{3}];
set_param(bloco,'Pabc',mat2str(([17 66  117]*1e3/2)*kHora,15));
set_param(bloco,'QLabc',mat2str(([10 38  68]*1e3/2)*kHora,15));
set_param(bloco,'QCabc',mat2str(([0 0 0])*kHora,15));
bloco = [mdl '/' nomes{4}];
set_param(bloco,'ActivePower',mat2str((230e3)*kHora,15));
set_param(bloco,'InductivePower',mat2str((132e3)*kHora,15));
set_param(bloco,'CapacitivePower',mat2str((0)*kHora,15));
bloco = [mdl '/' nomes{5}];
set_param(bloco,'ActivePower',mat2str((128e3)*kHora,15));
set_param(bloco,'InductivePower',mat2str((86e3)*kHora,15));
set_param(bloco,'CapacitivePower',mat2str((0)*kHora,15));
bloco = [mdl '/' nomes{6}];
set_param(bloco,'Pabcp',mat2str(([385 385 385 ]*1e3)*kHora,15));
set_param(bloco,'QLabcp',mat2str(([220 220 220]*1e3)*kHora,15));
set_param(bloco,'QCabcp',mat2str(([0  0  0])*kHora,15));
bloco = [mdl '/' nomes{7}];
set_param(bloco,'Pabc',mat2str(([17 66  117]*1e3/2)*kHora,15));
set_param(bloco,'QLabc',mat2str(([10 38  68]*1e3/2)*kHora,15));
set_param(bloco,'QCabc',mat2str(([0 0 0])*kHora,15));
bloco = [mdl '/' nomes{8}];
set_param(bloco,'Pabc',mat2str(([485 68 290]*1e3)*kHora,15));
set_param(bloco,'QLabc',mat2str(([190 60 212]*1e3)*kHora,15));
set_param(bloco,'QCabc',mat2str(([0 0 0])*kHora,15));
bloco = [mdl '/' nomes{9}];
set_param(bloco,'Pabcp',mat2str(([1e-6 1e-6 170 ]*1e3)*kHora,15));
set_param(bloco,'QLabcp',mat2str(([0 0 151]*1e3)*kHora,15));
set_param(bloco,'QCabcp',mat2str(([0  0  0])*kHora,15));
bloco = [mdl '/' nomes{10}];
set_param(bloco,'ActivePower',mat2str((170e3)*kHora,15));
set_param(bloco,'InductivePower',mat2str((125e3)*kHora,15));
set_param(bloco,'CapacitivePower',mat2str((0)*kHora,15));
fw = [mdl '/' sprintf('From\nWorkspace')];
set_param(fw,'VariableName','perfilFV','SampleTime','-1', ...
    'Interpolate','on','OutputAfterFinalValue','Holding final value');
fv = [mdl '/' sprintf('Three-Phase\nDynamic Load')];
set_param(fv,'ActiveReactivePowers',mat2str([perfil(1,2) 0],15));
set_param(mdl,'StartTime','0','StopTime','180');
% Nao altera solver, tensoes nominais, ligacoes nem tipos de carga.
save_system(mdl,arquivoCopia);
open_system(mdl);
fprintf('Modelo: %s\nHorario: %02dh | fator de carga: %.4f\n', ...
    mdl,horaEscolhida,kHora);
fprintf('FV inicial: %.2f kW | cenario: %s\n',-perfil(1,2)/1000,cenario);
fprintf('Dez cargas ajustadas; dois bancos de capacitores mantidos.\n');
fprintf('Execute Run. Nao rode novamente o script das curvas antes desse ensaio.\n');
% O SLX salvo ainda depende de perfilFV no Workspace. Ao reabrir o MATLAB,
% execute esta funcao novamente antes de simular.
end
