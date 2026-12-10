% Preserva o perfil anterior, sem sobrescrever um backup existente.
if exist('perfilFV','var') && ~exist('perfilFV_backup','var')
    perfilFV_backup = perfilFV;
end

% Recorte: 12h ate 15h, no horario de Brasilia.
selecao = minutoONS >= 12*60 & minutoONS <= 15*60;

minutoTrecho = minutoONS(selecao);
geracaoTrecho = solarONS_MW(selecao);

assert(numel(minutoTrecho) >= 2, 'Trecho insuficiente.');
assert(all(isfinite(geracaoTrecho)), 'Existem dados invalidos.');
assert(all(diff(minutoTrecho) == 1), ...
    'Existem lacunas no intervalo de um minuto.');
assert(max(geracaoTrecho) > 0, 'Geracao maxima invalida.');

% Preserva a escala temporal: tres horas = 10800 segundos.
tempoFV = (minutoTrecho - minutoTrecho(1))*60;

% Normalizacao pelo pico do trecho.
PpicoFV = 297530.863184378;  % W
potenciaFV = -PpicoFV * geracaoTrecho/max(geracaoTrecho);

% Convencao de carga: P negativo representa geracao.
% A terceira coluna e a referencia Q=0 para o caso sem controle.
perfilFV_ONS = [tempoFV, potenciaFV, zeros(size(tempoFV))];

figure;
plot(tempoFV/60, -potenciaFV/1000, 'LineWidth', 1.3);
grid on;
xlabel('Tempo desde 12h (min)');
ylabel('Potencia ativa gerada pela FV (kW)');
title('Perfil FV baseado no ONS — 15/10/2026 — 12h a 15h');

disp('Duracao do perfil (s):')
disp(tempoFV(end))

disp('Geracao minima e maxima (kW):')
disp([min(-potenciaFV), max(-potenciaFV)]/1000)