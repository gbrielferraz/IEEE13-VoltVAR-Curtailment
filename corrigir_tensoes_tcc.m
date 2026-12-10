function extremos = corrigir_tensoes_tcc(fatorCarga, fonteB, pastaSaida)
% CORRIGIR_TENSOES_TCC compara as prioridades P e Q no modelo diário.
%
% Coloque este arquivo e IEEE13_Diario_Curtailment.slx na pasta atual
% do MATLAB. Execute com Simulink e Specialized Power Systems disponíveis.
%
%   corrigir_tensoes_tcc(3, 1.042, 'resultados_original')
%   corrigir_tensoes_tcc(1.5, 1.01, 'resultados_teste')
%
% O primeiro comando usa a carga e a fonte do cenário original, sem hidráulica.
% O segundo testa um ponto de operação inicial. Confira os extremos antes
% de adotar os parâmetros. fatorCarga multiplica a carga de referência k.
%
% Use o modelo atualizado, sem o equivalente hidráulico.
% Se perfilFV diário estiver no workspace base, o script usa essa matriz.
% Caso contrário, usa a curva de entrada do 01_geracao_FV.fig original
% se estiver na pasta atual, ou pede o JSON solar do ONS.
% Formato: [tempo_s, P_W, Q_var], geração com P negativo.
%
% Saídas: os seis arquivos .fig, Tabelas 4 a 6 e verificação de 180 s.

arguments
    fatorCarga (1,1) double {mustBePositive, mustBeFinite} = 1.5
    fonteB (1,1) double {mustBePositive, mustBeFinite} = 1.01
    pastaSaida (1,:) char = 'graficos diarios'
end

modelo = 'IEEE13_Diario_Curtailment';
assert(~isempty(which([modelo '.slx'])), ...
    'Coloque IEEE13_Diario_Curtailment.slx na pasta atual ou no path.');
carregado = bdIsLoaded(modelo);
load_system(modelo);
if ~carregado
    aoSair = onCleanup(@() close_system(modelo, 0)); %#ok<NASGU>
end

assert(getSimulinkBlockHandle([modelo '/Hidro Equivalente']) == -1, ...
    'Use o IEEE13_Diario_Curtailment.slx atualizado, sem o bloco hidráulico.');
perfilFV = perfilSolarDiario();
fonteABC = [1.021 fonteB 1.0174];
limites = [0.93 1.05];

entrada = Simulink.SimulationInput(modelo);
entrada = entrada.setModelParameter('StopTime', '86400', ...
    'ReturnWorkspaceOutputs', 'on');
entrada = entrada.setVariable('perfilFV', perfilFV);
entrada = entrada.setBlockParameter(bloco(modelo, 3), ...
    'Voltage_phases', sprintf('%s*2401.78', mat2str(fonteABC, 15)));

% O .slx anexado já contém cargas parametrizadas em 3*k.
% Os bancos capacitivos (SIDs 5 e 14) ficam fora da escala.
grupos = {
    [1 7 12 13], {'Pabc', 'QLabc'};
    [11 16],     {'Pabcp', 'QLabcp'};
    [4 9 10 37], {'ActivePower', 'InductivePower'}
};
for linha = 1:size(grupos,1)
    for sid = grupos{linha,1}
        caminho = bloco(modelo, sid);
        for nome = grupos{linha,2}
            parametro = nome{1};
            original = get_param(caminho, parametro);
            entrada = entrada.setBlockParameter(caminho, parametro, ...
                sprintf('(%s)*%.17g', original, fatorCarga/3));
        end
    end
end

chavePrioridade = bloco(modelo, 144);
entradaP = entrada.setBlockParameter(chavePrioridade, 'Value', '0');
entradaQ = entrada.setBlockParameter(chavePrioridade, 'Value', '1');

fprintf('Prioridade P | carga %.4g*k | fonte B %.4f pu\n', fatorCarga, fonteB);
resultadoP = sim(entradaP);
[tP, vP] = extrairTensoes(resultadoP);
fprintf('Prioridade Q | carga %.4g*k | fonte B %.4f pu\n', fatorCarga, fonteB);
resultadoQ = sim(entradaQ);
[tQ, vQ] = extrairTensoes(resultadoQ);

fase = {'A'; 'B'; 'C'};
minP = min(vP, [], 1).';
minQ = min(vQ, [], 1).';
maxP = max(vP, [], 1).';
maxQ = max(vQ, [], 1).';
naFaixaP = minP >= limites(1) & maxP <= limites(2);
naFaixaQ = minQ >= limites(1) & maxQ <= limites(2);
extremos = table(fase, minP, minQ, maxP, maxQ, naFaixaP, naFaixaQ);
disp(extremos);
if ~all(naFaixaP & naFaixaQ)
    warning('Ainda ha fases fora de 0,93 a 1,05 pu na barra 675.');
end

if ~isfolder(pastaSaida)
    mkdir(pastaSaida);
end
writetable(extremos, fullfile(pastaSaida, 'Tabela_05_Extremos_Barra_675.csv'));
save(fullfile(pastaSaida, 'Simulacoes_Barra_675.mat'), ...
    'resultadoP', 'resultadoQ', 'fatorCarga', 'fonteABC', ...
    'perfilFV', 'extremos', 'limites', '-v7.3');
exportarResultadosDiarios(resultadoP, resultadoQ, tP, vP, tQ, vQ, pastaSaida);

fig = figure('Color', 'w', 'Position', [100 100 850 710]);
paineis = tiledlayout(fig, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
limInf = min([limites(1); vP(:); vQ(:)]) - 0.005;
limSup = max([limites(2); vP(:); vQ(:)]) + 0.005;
for j = 1:3
    ax = nexttile(paineis);
    curvaP = plot(ax, tP/3600, vP(:,j), '-', 'LineWidth', 1.25);
    hold(ax, 'on');
    curvaQ = plot(ax, tQ/3600, vQ(:,j), '--', 'LineWidth', 1.25);
    yline(ax, limites(1), 'k:', '0,93 pu', 'LineWidth', 1.2, ...
        'HandleVisibility', 'off');
    yline(ax, limites(2), 'k:', '1,05 pu', 'LineWidth', 1.2, ...
        'HandleVisibility', 'off');
    xlim(ax, [0 24]);
    xticks(ax, 0:4:24);
    ylim(ax, [limInf limSup]);
    ylabel(ax, 'Tensão (pu)');
    title(ax, ['Fase ' fase{j}]);
    grid(ax, 'on');
    if j == 1
        legend(ax, [curvaP curvaQ], {'Prioridade P', 'Prioridade Q'}, ...
            'Location', 'northoutside', 'Orientation', 'horizontal');
    end
end
xlabel(paineis, 'Horário (h)');
salvarFigura(paineis, pastaSaida, '04_tensoes_fases.fig');
exportarPerfilONS(perfilFV, pastaSaida);
executarTesteCurto(entradaP, entradaQ, perfilFV, pastaSaida);
end

function exportarResultadosDiarios(resultadoP, resultadoQ, tP, vP, tQ, vQ, pasta)
p = comandosDiarios(resultadoP);
q = comandosDiarios(resultadoQ);
legendas = {'Disponível', 'Prioridade P', 'Prioridade Q'};

painel = novaFigura(1);
ax = nexttile(painel);
plot(ax, p.t/3600, p.disponivel, 'k:', 'LineWidth', 1.3);
hold(ax, 'on');
plot(ax, p.t/3600, p.entregue, 'LineWidth', 1.2);
plot(ax, q.t/3600, q.entregue, '--', 'LineWidth', 1.2);
legend(ax, legendas, 'Location', 'best');
title(ax, 'Geração fotovoltaica disponível e entregue');
formatarEixo(ax, 'Potência ativa (kW)');
salvarFigura(painel, pasta, '01_geracao_FV.fig');

painel = novaFigura(2);
ax = nexttile(painel);
plot(ax, q.tCorte/3600, q.corte, 'LineWidth', 1.2);
formatarEixo(ax, 'Potência cortada (kW)');
ax = nexttile(painel);
plot(ax, q.tCorte/3600, q.energiaCorte, 'LineWidth', 1.2);
formatarEixo(ax, 'Energia cortada (kWh)');
salvarFigura(painel, pasta, '02_curtailment.fig');

painel = novaFigura(2);
ax = nexttile(painel);
plot(ax, p.tQ/3600, p.reativo, 'LineWidth', 1.2);
hold(ax, 'on');
plot(ax, q.tQ/3600, q.reativo, '--', 'LineWidth', 1.2);
legend(ax, legendas(2:3), 'Location', 'best');
formatarEixo(ax, 'Reativos fornecidos (kvar)');
ax = nexttile(painel);
[t, deltaQ] = diferencaAlinhada(p.tQ, p.reativo, q.tQ, q.reativo);
plot(ax, t/3600, deltaQ, 'LineWidth', 1.2);
formatarEixo(ax, 'Diferença Q − P (kvar)');
salvarFigura(painel, pasta, '03_reativos.fig');

[t, deltaV] = diferencaAlinhada(tP, vP, tQ, vQ);
painel = novaFigura(1);
fases = {'A'; 'B'; 'C'};
ax = nexttile(painel);
plot(ax, t/3600, deltaV, 'LineWidth', 1.2);
yline(ax, 0, 'k:', 'HandleVisibility', 'off');
legend(ax, {'Fase A', 'Fase B', 'Fase C'}, 'Location', 'best');
formatarEixo(ax, 'Diferença Q − P (pu)');
salvarFigura(painel, pasta, '05_variacao_tensao.fig');

indicador = {'P disponível máxima (kW)'; 'P entregue máxima (kW)'; ...
    'P entregue mínima (kW)'; 'Corte máximo após 5 s (kW)'; ...
    'Energia cortada (kWh)'; 'Energia disponível cortada (%)'; ...
    'Fornecimento reativo máximo (kvar)'};
indicadores = table(indicador, resumo(p), resumo(q), ...
    'VariableNames', {'Indicador','PrioridadeP','PrioridadeQ'});
writetable(indicadores, fullfile(pasta, 'Tabela_04_Indicadores_Diarios.csv'));

dif = table(fases, min(deltaV,[],1).', max(deltaV,[],1).', mean(deltaV,1).', ...
    'VariableNames', {'Fase','Min_pu','Max_pu','Media_pu'});
writetable(dif, fullfile(pasta, 'Tabela_06_Diferenca_Tensao.csv'));
end

function c = comandosDiarios(resultado)
[c.t, c.entregue] = lerComando(resultado, 'P675', -1e-3);
[t, disponivel] = lerComando(resultado, 'PdisponivelFV', -1e-3);
c.disponivel = interp1(t, disponivel, c.t, 'linear');
assert(all(isfinite(c.disponivel)), 'PdisponivelFV não cobre todo o registro P675.');
[c.tQ, c.reativo] = lerComando(resultado, 'Q675', -1e-3);
[c.tCorte, c.corte] = lerComando(resultado, 'PcorteFV', 1e-3);
c.energiaCorte = cumtrapz(c.tCorte/3600, c.corte);
c.energiaDisponivel = trapz(t/3600, disponivel);
end

function [t, y] = lerComando(resultado, nome, escala, duracao)
if nargin < 4
    duracao = 86400;
end
serie = resultado.get(nome);
[t, indices] = unique(serie.Time(:), 'last');
dados = double(serie.Data(:));
y = escala*dados(indices);
assert(numel(dados) == numel(serie.Time) && all(isfinite(y)) && ...
    abs(t(1)) < 0.11 && abs(t(end)-duracao) < 0.11, ...
    'O registro %s deve ser escalar e cobrir a simulação.', nome);
end

function valores = resumo(c)
valores = [max(c.disponivel); max(c.entregue); min(c.entregue); ...
    max(c.corte(c.tCorte >= 5)); c.energiaCorte(end); ...
    100*c.energiaCorte(end)/c.energiaDisponivel; max(c.reativo)];
end

function [t, delta] = diferencaAlinhada(tP, p, tQ, q)
comum = tP >= tQ(1) & tP <= tQ(end);
t = tP(comum);
assert(numel(t) >= 2, 'Os registros P e Q não têm intervalo comum.');
delta = interp1(tQ, q, t, 'linear') - p(comum,:);
end

function painel = novaFigura(n)
fig = figure('Color', 'w', 'Position', [100 100 850 260*n]);
painel = tiledlayout(fig, n, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
end

function formatarEixo(ax, rotulo)
xlim(ax, [0 24]);
xticks(ax, 0:4:24);
ylabel(ax, rotulo);
grid(ax, 'on');
end

function salvarFigura(painel, pasta, nome)
xlabel(painel, 'Horário (h)');
savefig(ancestor(painel, 'figure'), fullfile(pasta, nome));
end

function exportarPerfilONS(perfilFV, pasta)
painel = novaFigura(1);
ax = nexttile(painel);
plot(ax, perfilFV(:,1)/3600, -perfilFV(:,2)/1000, 'LineWidth', 1.3);
xline(ax, 21.2, 'k:', 'Fim do registro ONS', 'HandleVisibility', 'off');
title(ax, 'Perfil solar do ONS — Sudeste/Centro-Oeste');
formatarEixo(ax, 'Potência FV escalonada (kW)');
salvarFigura(painel, pasta, '06_perfis_ONS.fig');
end

function executarTesteCurto(entradaP, entradaQ, perfil, pasta)
% Recorte de 180 s junto ao primeiro pico diário, com os mesmos 300 kVA.
[~, pico] = min(perfil(:,2));
inicio = min(max(perfil(pico,1)-180, 0), 86400-180);
tempo = perfil(:,1);
amostras = [inicio; tempo(tempo > inicio & tempo < inicio+180); inicio+180];
trecho = [amostras-inicio, interp1(tempo, perfil(:,2:3), amostras)];
fprintf('Teste de 180 s | início %.4f h no perfil diário\n', inicio/3600);
entradaP = entradaP.setModelParameter('StopTime', '180');
entradaQ = entradaQ.setModelParameter('StopTime', '180');
curtoP = sim(entradaP.setVariable('perfilFV', trecho));
curtoQ = sim(entradaQ.setVariable('perfilFV', trecho));
prioridade = {'P'; 'Q'};
metricas = [resumoCurto(curtoP); resumoCurto(curtoQ)];
tabela = [table(prioridade, repmat(inicio/3600,2,1), ...
    'VariableNames', {'Prioridade','Inicio_h'}), array2table(metricas, ...
    'VariableNames', {'Pdisp_kW','Pent_kW','Pcorte_kW','Qforn_kvar', ...
    'ScomandoMax_kVA','ErroBalancoMax_W','Peletrica_kW','Qeletrica_kvar', ...
    'Seletrica_kVA','IA_pico_A','IB_pico_A','IC_pico_A'})];
writetable(tabela, fullfile(pasta, 'Verificacao_180s.csv'));
save(fullfile(pasta, 'Simulacoes_180s.mat'), 'curtoP', 'curtoQ', ...
    'trecho', 'inicio', '-v7.3');
end

function valores = resumoCurto(resultado)
[t, p] = lerComando(resultado, 'P675', -1e-3, 180);
[tq, q] = lerComando(resultado, 'Q675', -1e-3, 180);
[td, dispFV] = lerComando(resultado, 'PdisponivelFV', -1e-3, 180);
[tc, corte] = lerComando(resultado, 'PcorteFV', 1e-3, 180);
comum = t >= max([5 tq(1) td(1) tc(1)]) & ...
    t <= min([tq(end) td(end) tc(end)]);
assert(any(comum), 'Os comandos do teste curto não têm intervalo comum.');
tempo = t(comum);
q = interp1(tq,q,tempo);
dispFV = interp1(td,dispFV,tempo);
corte = interp1(tc,corte,tempo);
p = p(comum);
v = fasoresFinais(resultado.get('VabcFV'));
i = fasoresFinais(resultado.get('IabcFV'));
s = -0.5*sum(v.*conj(i))/1000;
valores = [dispFV(end), p(end), corte(end), q(end), ...
    max(hypot(p,q)), 1000*max(abs(dispFV-p-corte)), ...
    real(s), imag(s), abs(s), abs(i)];
end

function abc = fasoresFinais(serie)
dados = squeeze(serie.Data);
if serie.IsTimeFirst
    abc = dados(end,:);
else
    abc = dados(:,end).';
end
assert(numel(abc) == 3 && all(isfinite(abc)), ...
    'A medição de terminal deve conter três fasores.');
end

function caminho = bloco(modelo, sid)
% Os identificadores pertencem ao IEEE13_Diario_Curtailment.slx anexado.
handle = Simulink.ID.getHandle(sprintf('%s:%d', modelo, sid));
caminho = getfullname(handle);
end

function [tempo, tensoes] = extrairTensoes(resultado)
% V675 já é a magnitude fase-terra em pu após o ganho do modelo.
serie = resultado.get('V675');
tempo = serie.Time(:);
tensoes = squeeze(serie.Data);
if ~serie.IsTimeFirst
    tensoes = tensoes.';
end
assert(isequal(size(tensoes), [numel(tempo) 3]), ...
    'V675 deve ter três canais de tensão, na ordem A, B, C.');
assert(~isempty(tempo) && abs(tempo(end) - 86400) < 0.11, ...
    'V675 não cobre a simulação diária até 24 h.');
sel = tempo >= 5;
tempo = tempo(sel);
tensoes = tensoes(sel,:);
assert(~isempty(tensoes) && isreal(tensoes) && all(isfinite(tensoes(:))), ...
    'V675 contém magnitudes inválidas após os primeiros 5 s.');
end

function fv = perfilSolarDiario()
if evalin('base', 'exist(''perfilFV'',''var'')')
    fv = evalin('base', 'perfilFV');
    if perfilValido(fv, 1272*60)
        fv = completarDia(fv);
        return
    end
    fprintf('O perfil FV atual não cobre o dia. Selecione o JSON solar original.\n');
end

referencia = fullfile(pwd, '01_geracao_FV.fig');
if isfile(referencia)
    fv = recuperarEntradaSolar(referencia);
    fprintf('Entrada solar recuperada do 01_geracao_FV.fig original.\n');
    return
end

solarONS = lerONS('Selecione o JSON de geração solar do ONS', 1272);
picoJanela = max(solarONS(721:901,2));
assert(picoJanela > 0, 'O pico solar entre 12 h e 15 h deve ser positivo.');
escala = 297530.863184378 / picoJanela;
fv = completarDia([solarONS(:,1)*60, -escala*solarONS(:,2), ...
    zeros(size(solarONS,1),1)]);
end

function fv = recuperarEntradaSolar(arquivo)
fig = openfig(arquivo, 'new', 'invisible');
fechar = onCleanup(@() close(fig)); %#ok<NASGU>
linhas = findall(fig, 'Type', 'line');
nomes = string(get(linhas, {'DisplayName'}));
entrada = linhas(contains(nomes, 'Disponível'));
assert(isscalar(entrada), ...
    'A figura deve conter uma única curva identificada como Disponível.');
t = round(3600*double(entrada.XData(:)));
p = double(entrada.YData(:));
assert(isequal(t, (0:10:86400).') && numel(p) == numel(t) && ...
    all(isfinite(p) & p >= 0) && abs(max(p)-297.530863184378) < 0.001 && ...
    abs(trapz(t/3600,p)-1820.96605) < 0.01, ...
    'A curva disponível deve corresponder à entrada solar do TCC.');
minutos = mod(t,60) == 0;
assert(max(abs(interp1(t(minutos),p(minutos),t)-p)) < 1e-6, ...
    'A curva disponível não corresponde à interpolação dos dados por minuto.');
fv = [t(minutos), -1000*p(minutos), zeros(nnz(minutos),1)];
end

function dados = lerONS(titulo, minutoFinal)
[nome, pasta] = uigetfile('*.json', titulo);
assert(~isequal(nome, 0), 'Seleção cancelada. Forneça o perfil solar diário do ONS.');
json = jsondecode(fileread(fullfile(pasta, nome)));
dados = zeros(numel(json.rows), 2);
for j = 1:size(dados,1)
    dados(j,:) = [json.rows(j).c(1).v, json.rows(j).c(2).v];
end
assert(isequal(dados(:,1), (0:minutoFinal).') && ...
    all(isfinite(dados(:,2)) & dados(:,2) >= 0), ...
    'O JSON não corresponde à cobertura diária e aos dados descritos no TCC.');
end

function valido = perfilValido(perfil, fimOriginal)
valido = isnumeric(perfil) && isreal(perfil) && size(perfil,2) == 3 && ...
    size(perfil,1) >= 2 && all(isfinite(perfil(:))) && ...
    perfil(1,1) == 0 && any(perfil(end,1) == [fimOriginal 86400]) && ...
    all(diff(perfil(:,1)) > 0) && all(perfil(:,2) <= 0) && ...
    all(perfil(:,3) == 0) && any(perfil(:,2) < 0);
end

function perfil = completarDia(perfil)
if perfil(end,1) < 86400
    perfil(end+1,:) = [86400, perfil(end,2:3)];
end
end
