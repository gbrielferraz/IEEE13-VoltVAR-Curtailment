function pastaGraficos = simular_graficos_demanda_24h(arquivo, pastaGraficos, passoMin)
% Recria os seis gráficos com demanda ONS interpolada e aplicada por patamares.
% Usa o MAT Resultados_Demanda_24h da rodada de 72 ensaios.
% Cada trecho é reinicializado e tem 30 s prévios de acomodação.
% passoMin = 15 por padrão. Use 5 para degraus menores ou 60 para o caso anterior.

if nargin < 1 || isempty(arquivo)
    [nome, pasta] = uigetfile('*.mat','Selecione Resultados_Demanda_24h.mat');
    assert(~isequal(nome,0),'Seleção cancelada.');
    arquivo = fullfile(pasta,nome);
end
if nargin < 2 || isempty(pastaGraficos)
    pastaGraficos = fullfile(pwd,'graficos diarios demanda interpolada');
end
if nargin < 3 || isempty(passoMin)
    passoMin = 15;
end
validateattributes(passoMin, {'numeric'}, {'scalar','real','finite','integer','positive'});
assert(mod(60,passoMin)==0, 'Use um passo em minutos que divida 60.');
duracaoTrecho = passoMin*60;
inicioTrechos = (0:duracaoTrecho:86400-duracaoTrecho).';
nTrechos = numel(inicioTrechos);
referencia = load(arquivo,'base','demanda','fatorPico');
assert(all(isfield(referencia,{'base','demanda','fatorPico'})), ...
    'Selecione o Resultados_Demanda_24h.mat gerado pelo demanda_24h_tcc.');
perfilFV = referencia.base.perfilFV;
perfilCarga = referencia.demanda.perfilCarga;
fatorONS = interp1(perfilCarga(:,1),perfilCarga(:,2),inicioTrechos,'linear');
fatorCarga = referencia.fatorPico*fatorONS;
assert(all(isfinite(fatorCarga) & fatorCarga > 0),'A demanda deve cobrir as 24 horas.');
assert(size(perfilFV,2)==3 && all(isfinite(perfilFV(:))) && ...
    all(diff(perfilFV(:,1))>0) && perfilFV(1,1)==0 && perfilFV(end,1)>=86400, ...
    'O perfilFV deve cobrir as 24 horas em segundos e ter três colunas.');
modelo = 'IEEE13_Diario_Curtailment';
load_system(modelo);
assert(getSimulinkBlockHandle([modelo '/Hidro Equivalente']) == -1, ...
    'Use o modelo diário sem hidráulica.');
fprintf('Modelo: %s\n',get_param(modelo,'FileName'));
fprintf('Comprimento do trecho 692–675: %s\n',get_param(bloco(modelo,40),'Length'));

acomodacao = 30;
dt = 0.1;
tLocal = (0:dt:duracaoTrecho).';
nPorTrecho = numel(tLocal)-1;
tempo = (0:dt:86400).';
nomes = {'P675','Q675','PcorteFV','V675','V1_675'};
canais = [1 1 1 3 1];
dados.perfilFV = perfilFV;
for c = {'resultadoP','resultadoQ'}
    for s = 1:numel(nomes)
        dados.(c{1}).(nomes{s}) = struct('Time',tempo, ...
            'Data',NaN(numel(tempo),canais(s)),'IsTimeFirst',true);
    end
end
entrada = Simulink.SimulationInput(modelo);
entrada = entrada.setModelParameter('StopTime',num2str(duracaoTrecho+acomodacao), ...
    'ReturnWorkspaceOutputs','on');
swing = bloco(modelo,3);
entrada = entrada.setBlockParameter(swing,'Resistance','1e-5');
entrada = entrada.setBlockParameter(swing,'Voltage_phases', ...
    sprintf('%s*2401.78',mat2str(reshape(referencia.base.fonteABC,1,3),15)));
chave = bloco(modelo,144);
grupos = {
    [1 7 12 13], {'Pabc','QLabc'};
    [11 16],     {'Pabcp','QLabcp'};
    [4 9 10 37], {'ActivePower','InductivePower'}
};
casos = {'resultadoP','resultadoQ'};
for h = 1:nTrechos
    inicio = inicioTrechos(h);
    fim = inicio+duracaoTrecho;
    tOrig = perfilFV(:,1);
    tSolar = [inicio; tOrig(tOrig>inicio & tOrig<fim); fim];
    pSolar = interp1(tOrig,perfilFV(:,2:3),tSolar,'linear');
    perfilHora = [0 pSolar(1,:); (acomodacao + (tSolar-inicio)), pSolar];
    entradaHora = entrada.setVariable('perfilFV',perfilHora);
    for g = 1:size(grupos,1)
        for sid = grupos{g,1}
            caminho = bloco(modelo,sid);
            for parametro = grupos{g,2}
                nome = parametro{1};
                entradaHora = entradaHora.setBlockParameter(caminho,nome, ...
                    sprintf('(%s)*%.17g',get_param(caminho,nome),fatorCarga(h)/3));
            end
        end
    end
    n = nPorTrecho + double(h==nTrechos);
    indices = (h-1)*nPorTrecho + (1:n);
    for c = 1:2
        fprintf('%02d:%02d | prioridade %s | fator de carga %.4f\n', ...
            floor(inicio/3600),mod(inicio/60,60),casos{c}(end),fatorCarga(h));
        caso = entradaHora.setBlockParameter(chave,'Value',num2str(c-1));
        resultado = sim(caso);
        if h == 1 && c == 1
            fprintf('Primeiro trecho concluído. Serão %d simulações ao todo.\n', 2*nTrechos);
        end
        for s = 1:numel(nomes)
            serie = resultado.get(nomes{s});
            v = squeeze(double(serie.Data));
            if canais(s)==1
                v = v(:);
            elseif ~serie.IsTimeFirst
                v = v.';
            end
            [t, ia] = unique(serie.Time(:),'last');
            dados.(casos{c}).(nomes{s}).Data(indices,:) = ...
                alinhar(t,v(ia,:),acomodacao+tLocal(1:n),nomes{s});
        end
    end
end
if ~isfolder(pastaGraficos)
    mkdir(pastaGraficos);
end
resultadoP = dados.resultadoP;
resultadoQ = dados.resultadoQ;
save(fullfile(pastaGraficos,'Simulacoes_Diarias_Demanda.mat'), ...
    'resultadoP','resultadoQ','perfilFV','perfilCarga','fatorCarga','fatorONS', ...
    'acomodacao','referencia','passoMin','inicioTrechos','-v7.3');
exportarGraficos(dados,perfilFV,fatorONS,inicioTrechos,passoMin,pastaGraficos);
end

function caminho = bloco(modelo,sid)
caminho = getfullname(Simulink.ID.getHandle(sprintf('%s:%d',modelo,sid)));
end

function exportarGraficos(dados,perfilFV,fatorONS,inicioTrechos,passoMin,pastaGraficos)
% Potências em kW/kvar, geração e fornecimento com sinal positivo.
[tP, pP] = lerSerie(dados.resultadoP, 'P675', 1);
[t, pQ] = lerSerie(dados.resultadoQ, 'P675', 1);
[tQP, qP] = lerSerie(dados.resultadoP, 'Q675', 1);
[tQQ, qQ] = lerSerie(dados.resultadoQ, 'Q675', 1);
[tC, corte] = lerSerie(dados.resultadoQ, 'PcorteFV', 1);

disponivel = alinhar(perfilFV(:,1), -perfilFV(:,2)/1000, t, 'perfilFV');
entregueP = alinhar(tP, -pP/1000, t, 'P675 prioridade P');
entregueQ = -pQ/1000;
reativoP = alinhar(tQP, -qP/1000, t, 'Q675 prioridade P');
reativoQ = alinhar(tQQ, -qQ/1000, t, 'Q675 prioridade Q');
corte = corte/1000;
energiaCortada = cumtrapz(tC, corte)/3600;

% Tensões em pu e diferença Q menos P no mesmo instante.
[tVP, vP] = lerSerie(dados.resultadoP, 'V675', 3);
[tVQ, vQ] = lerSerie(dados.resultadoQ, 'V675', 3);
validos = tVP >= 5 & tVP >= tVQ(1) & tVP <= tVQ(end);
tV = tVP(validos);
assert(numel(tV) >= 2, 'As tensões P e Q não têm intervalo comum após 5 s.');
vP = vP(validos,:);
vQ = alinhar(tVQ, vQ, tV, 'V675 prioridade Q');
deltaV = vQ - vP;
fprintf('Corte máximo Q: %.6g kW | Energia cortada: %.6g kWh\n', ...
    max(corte), energiaCortada(end));
fprintf('Máximo |Q| (P/Q): %.6g / %.6g kvar | Máximo |deltaV|: %.6g pu\n', ...
    max(abs(reativoP)), max(abs(reativoQ)), max(abs(deltaV(:))));
diagnosticarVoltVar(dados.resultadoP, perfilFV, 'P');
diagnosticarVoltVar(dados.resultadoQ, perfilFV, 'Q');

% A redução de pontos serve apenas para o desenho.
idxP = indicesPlot(t);
idxC = indicesPlot(tC);
idxV = indicesPlot(tV);
hora = t(idxP)/3600;
horaC = tC(idxC)/3600;
horaV = tV(idxV)/3600;

azul = [0.00 0.35 0.70];
laranja = [0.85 0.33 0.10];
figuras = gobjects(6,1);
nomes = {'01_geracao_FV', '02_curtailment', '03_reativos', ...
    '04_tensoes_fases', '05_variacao_tensao', '06_perfis_ONS'};

%% 1 — Geração disponível e entregue
figuras(1) = figure('Color','w','Position',[100 100 1150 520]);
plot(hora, disponivel(idxP), 'k--', 'LineWidth', 1.6);
hold on
plot(hora, entregueP(idxP), 'Color', azul, 'LineWidth', 1.2);
plot(hora, entregueQ(idxP), 'Color', laranja, 'LineWidth', 1.4);
xline(21.2, ':', 'Início do prolongamento FV', 'HandleVisibility','off');
formatar(gca, 'Potência ativa (kW)');
xlabel('Hora do perfil ONS');
title('Geração fotovoltaica disponível e entregue');
legend('Disponível — referência escalonada', 'Entregue — prioridade P', ...
    'Entregue — prioridade Q', 'Location','southoutside');

%% 2 — Potência cortada e energia acumulada
figuras(2) = figure('Color','w','Position',[100 100 1150 680]);
tiledlayout(2,1,'TileSpacing','compact');
nexttile
area(horaC, corte(idxC), 'FaceColor', laranja, 'FaceAlpha', 0.35, ...
    'EdgeColor', laranja);
formatar(gca, 'Potência cortada (kW)');
title('Curtailment fotovoltaico — prioridade Q');

nexttile
plot(horaC, energiaCortada(idxC), 'Color', laranja, 'LineWidth', 1.6);
formatar(gca, 'Energia cortada acumulada (kWh)');
xlabel('Hora do perfil ONS');
title(sprintf('Energia cortada no dia: %.2f kWh', energiaCortada(end)));

%% 3 — Fornecimento de reativos
figuras(3) = figure('Color','w','Position',[100 100 1150 680]);
tiledlayout(2,1,'TileSpacing','compact');
nexttile
plot(hora, reativoP(idxP), 'Color', azul, 'LineWidth', 1.3);
hold on
plot(hora, reativoQ(idxP), 'Color', laranja, 'LineWidth', 1.3);
formatar(gca, 'Reativos fornecidos (kvar)');
title('Fornecimento de potência reativa pela FV');
legend('Prioridade P', 'Prioridade Q', 'Location','best');

nexttile
plot(hora, reativoQ(idxP)-reativoP(idxP), 'Color', laranja, 'LineWidth', 1.3);
yline(0,'k:','HandleVisibility','off');
formatar(gca, 'DeltaQ fornecido (kvar)');
xlabel('Hora do perfil ONS');
title('Diferença entre estratégias — prioridade Q menos prioridade P');

%% 4 — Tensões por fase e faixa adequada do PRODIST
figuras(4) = figure('Color','w','Position',[70 60 1350 850]);
painel = tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
fases = {'A','B','C'};
for fase = 1:3
    valores = [vP(:,fase); vQ(:,fase)];
    faixa = [min(valores), max(valores)];
    for coluna = 1:2
        ax = nexttile(painel);
        plot(ax, horaV, vP(idxV,fase), 'Color', azul, 'LineWidth', 1.3);
        hold(ax,'on');
        plot(ax, horaV, vQ(idxV,fase), '--', 'Color', laranja, 'LineWidth', 1.3);
        formatar(ax, 'Tensão (pu)');
        if coluna == 1
            yline(ax, 0.93, 'k:', '0,93 pu', 'LineWidth', 1.2, 'HandleVisibility','off');
            yline(ax, 1.05, 'k:', '1,05 pu', 'LineWidth', 1.2, 'HandleVisibility','off');
            ylim(ax, [min(faixa(1),0.93)-0.008, max(faixa(2),1.05)+0.008]);
            title(ax, ['Fase ' fases{fase} ' | Faixa adequada']);
            if fase == 1
                legend(ax, 'Prioridade P', 'Prioridade Q', 'Location','best');
            end
        else
            margem = max(0.12*diff(faixa), 1e-5);
            ylim(ax, faixa + [-margem margem]);
            ytickformat(ax, '%.5f');
            title(ax, ['Fase ' fases{fase} ' | Escala ampliada']);
        end
    end
end
xlabel(painel, 'Hora do perfil ONS');
title(painel, sprintf('Tensões na barra 675 | demanda atualizada a cada %d min',passoMin));

%% 5 — Diferença de tensão no mesmo instante
figuras(5) = figure('Color','w','Position',[100 100 1150 520]);
plot(horaV, deltaV(idxV,:), 'LineWidth', 1.3);
yline(0,'k:','HandleVisibility','off');
formatar(gca, 'DeltaV = V_{prioridade Q} - V_{prioridade P} (pu)');
xlabel('Hora do perfil ONS');
maxDelta = max(abs(deltaV(:)));
if maxDelta > 0
    ylim(1.1*maxDelta*[-1 1]);
end
title(sprintf('Diferença de tensão entre estratégias | máximo absoluto: %.3g pu', maxDelta));
legend('Fase A','Fase B','Fase C','Location','best');

%% 6 — Perfis de entrada
figuras(6) = figure('Color','w','Position',[100 100 1150 650]);
paineis = tiledlayout(2,1,'TileSpacing','compact');
ax = nexttile(paineis);
plot(ax, perfilFV(:,1)/3600, -perfilFV(:,2)/1000, 'Color', laranja, 'LineWidth',1.4);
formatar(ax, 'Geração FV (kW)');
title(ax, 'Perfil solar escalonado');
ax = nexttile(paineis);
stairs(ax, [inicioTrechos; 86400]/3600, [fatorONS; fatorONS(end)], 'Color', azul, 'LineWidth',1.4);
formatar(ax, 'Demanda / pico diário');
title(ax, sprintf('Demanda ONS interpolada | patamares de %d min',passoMin));
xlabel(paineis, 'Hora do dia');

%% Salvar os seis gráficos em PNG e FIG
if ~isfolder(pastaGraficos)
    mkdir(pastaGraficos);
end
for nfig = 1:numel(figuras)
    set(findall(figuras(nfig),'Type','axes'), 'FontSize',11,'FontName','Arial');
    base = fullfile(pastaGraficos, nomes{nfig});
    exportgraphics(figuras(nfig), [base '.png'], 'Resolution', 300);
    savefig(figuras(nfig), [base '.fig']);
end
fprintf('\nSeis gráficos salvos em PNG e FIG na pasta %s\n', pastaGraficos);
end

function diagnosticarVoltVar(resultado, perfilFV, prioridade)
if ~any(strcmp(fieldnames(resultado), 'V1_675'))
    fprintf('Prioridade %s: registro V1_675 indisponível.\n', prioridade);
    return
end
[t, v1] = lerSerie(resultado, 'V1_675', 1);
potencia = alinhar(perfilFV(:,1), -perfilFV(:,2), t, 'perfilFV');
emOperacao = t >= 5 & potencia > 0.01*max(-perfilFV(:,2));
if any(emOperacao)
    v1 = v1(emOperacao);
    fprintf('Prioridade %s | V1 com FV acima de 1%%: %.6f a %.6f pu\n', ...
        prioridade, min(v1), max(v1));
    fprintf('Amostras de V1 fora da zona morta [0,98; 1,02] pu: %.3f %%\n', ...
        100*mean(v1 < 0.98 | v1 > 1.02));
end
end

function [tempo, valores] = lerSerie(resultado, nome, canais)
serie = resultado.(nome);
tempo = serie.Time(:);
valores = squeeze(double(serie.Data));
if canais == 1
    valores = valores(:);
elseif ~serie.IsTimeFirst
    valores = valores.';
end
assert(isequal(size(valores), [numel(tempo) canais]), ...
    '%s deve conter %d canal(is).', nome, canais);
[tempo, idx] = unique(tempo, 'last');
valores = valores(idx,:);
assert(numel(tempo) >= 2 && all(isfinite(tempo)) && ...
    all(isfinite(valores(:))) && isreal(valores) && ...
    abs(tempo(1)) <= 0.11 && abs(tempo(end)-86400) <= 0.11, ...
    '%s deve conter dados válidos da simulação de 24 h.', nome);
end

function y = alinhar(tOrigem, x, tDestino, nome)
% Corrige apenas diferenças numéricas nos extremos das bases de tempo.
tConsulta = tDestino;
tol = 1e-7;
tConsulta(tConsulta < tOrigem(1) & tConsulta >= tOrigem(1)-tol) = tOrigem(1);
tConsulta(tConsulta > tOrigem(end) & tConsulta <= tOrigem(end)+tol) = tOrigem(end);
y = interp1(tOrigem, x, tConsulta, 'linear');
assert(all(isfinite(y(:))), 'O registro %s não cobre a base de tempo de destino.', nome);
end

function idx = indicesPlot(tempo)
passo = max(1, round(10/median(diff(tempo))));
idx = unique([1:passo:numel(tempo), numel(tempo)]);
end

function formatar(ax, rotulo)
grid(ax,'on');
xlim(ax,[0 24]);
xticks(ax,0:2:24);
ylabel(ax,rotulo);
end
