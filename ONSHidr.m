[nome, pasta] = uigetfile('*.json', ...
    'Selecione ONS_Hidraulica_SECO_20261015.json');
if isequal(nome,0)
    return
end

dadosHidro = jsondecode(fileread(fullfile(pasta,nome)));

N = numel(dadosHidro.rows);
minutoHidro = zeros(N,1);
hidroMW = zeros(N,1);

for k = 1:N
    minutoHidro(k) = dadosHidro.rows(k).c(1).v;
    hidroMW(k) = dadosHidro.rows(k).c(2).v;
end

% Mesmo intervalo da FV: 12h a 15h.
selH = minutoHidro >= 720 & minutoHidro <= 900;
selFV = minutoONS >= 720 & minutoONS <= 900;

assert(nnz(selH) == 181 && all(diff(minutoHidro(selH)) == 1), ...
    'Confira os pontos do perfil hidraulico.');

% Mesmo fator usado para converter a curva solar de MW para W.
escalaONS = 297530.863184378 / max(solarONS_MW(selFV));

tempoHidro = (minutoHidro(selH)-720)*60;
PHidro_W = hidroMW(selH)*escalaONS;

% Convencao de carga: geracao tem P negativo.
perfilHidro = [tempoHidro, -PHidro_W, zeros(size(PHidro_W))];

PHidro0 = perfilHidro(1,2);

figure('Color','w');
plot(12+tempoHidro/3600, PHidro_W/1000,'LineWidth',1.5);
grid on;
xlabel('Horario de Brasilia (h)');
ylabel('Geracao hidraulica equivalente (kW)');
title('Perfil hidraulico baseado no ONS — 15/10/2026');

disp('Geracao hidraulica inicial, minima e maxima (kW):')
disp([PHidro_W(1), min(PHidro_W), max(PHidro_W)]/1000)