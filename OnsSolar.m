[nome, pasta] = uigetfile('*.json', 'Selecione o arquivo do ONS');
if isequal(nome,0)
    return
end

dadosONS = jsondecode(fileread(fullfile(pasta,nome)));

N = numel(dadosONS.rows);
minutoONS = zeros(N,1);
solarONS_MW = zeros(N,1);

for k = 1:N
    minutoONS(k) = dadosONS.rows(k).c(1).v;
    solarONS_MW(k) = dadosONS.rows(k).c(2).v;
end

figure;
plot(minutoONS/60, solarONS_MW, 'LineWidth', 1.3);
grid on;
xlabel('Hora do dia — Brasília');
ylabel('Geração solar (MW)');
title('ONS — Sudeste/Centro-Oeste — 15/10/2026');
xlim([0 24]);
xticks(0:2:24);