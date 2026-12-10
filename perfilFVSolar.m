% Carrega o perfil solar na variavel usada pelo From Workspace.
perfilFV = perfilFV_ONS;

% Evita interferencia nos calculos complexos.
clear i j

% Modelo atual com FV e hidraulica.
mdl = 'IEEE13_FV_Hidro';

% Tres horas de tempo simulado.
set_param(mdl,'StopTime',num2str(perfilFV(end,1)));

% Inicia a simulacao.
sim(mdl);