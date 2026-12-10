function resumo = graficos_tres_cenarios(arquivoPQ, arquivoCorte, pasta, Snom_kVA)
% Compara as três simulações contínuas de 24 h já salvas.
if nargin < 1 || isempty(arquivoPQ)
    arquivoPQ = selecionar('Selecione Simulacoes_Barra_675.mat (P e Q)');
end
if nargin < 2 || isempty(arquivoCorte)
    arquivoCorte = selecionar('Selecione Simulacao_So_Curtailment.mat');
end
if nargin < 3 || isempty(pasta)
    pasta = fullfile(pwd,'graficos_tres_cenarios_680');
end
if nargin < 4
    Snom_kVA = [];
end
if ~isempty(Snom_kVA)
    validateattributes(Snom_kVA, {'numeric'}, {'scalar','real','finite','positive'});
end
campos = {'perfilFV','perfilCarga','Ppico680_W','Qpico680_var'};
pq = load(arquivoPQ,'resultadoP','resultadoQ',campos{:});
sc = load(arquivoCorte,'resultadoSoCorte',campos{:});
assert(all(isfield(pq,[{'resultadoP','resultadoQ'},campos])) && ...
    all(isfield(sc,[{'resultadoSoCorte'},campos])), ...
    'Confira os MATs das rodadas com a carga variável na barra 680.');
for k = 1:numel(campos)
    campo = campos{k};
    assert(isequal(pq.(campo),sc.(campo)), ...
        'Os arquivos têm entradas diferentes em %s.',campo);
end
casos = {pq.resultadoP,pq.resultadoQ,sc.resultadoSoCorte};
nomes = {'Prioridade P','Prioridade Q','Só curtailment'};
cores = [0 .35 .70; .85 .33 .10; .48 .23 .64];
estilos = {'-','-','-'};
fases = {'Fase A','Fase B','Fase C'};
for c = 1:3
    [tP{c},p{c}] = lerSerie(casos{c},'P675',1); %#ok<AGROW>
    [tQ{c},q{c}] = lerSerie(casos{c},'Q675',1); %#ok<AGROW>
    [tC{c},corte{c}] = lerSerie(casos{c},'PcorteFV',1); %#ok<AGROW>
    [tV{c},v{c}] = lerSerie(casos{c},'V675',3); %#ok<AGROW>
    p{c} = -p{c}/1000;
    q{c} = -q{c}/1000;
    corte{c} = corte{c}/1000;
    comumPQ = tP{c} >= max(5,tQ{c}(1)) & tP{c} <= tQ{c}(end);
    assert(nnz(comumPQ)>1,'P675 e Q675 não têm intervalo comum após 5 s.');
    tPQ{c} = tP{c}(comumPQ); %#ok<AGROW>
    pPQ{c} = p{c}(comumPQ); %#ok<AGROW>
    qPQ{c} = alinhar(tQ{c},q{c},tPQ{c},'Q675'); %#ok<AGROW>
    sPQ{c} = hypot(pPQ{c},qPQ{c}); %#ok<AGROW>
    picoS(c,1) = max(sPQ{c}); %#ok<AGROW>
    energia{c} = cumtrapz(tC{c}/3600,corte{c}); %#ok<AGROW>
    picoP(c,1) = max(p{c}); %#ok<AGROW>
    maxQ(c,1) = max(abs(q{c}(tQ{c}>=5))); %#ok<AGROW>
    energiaCortada(c,1) = energia{c}(end); %#ok<AGROW>
    minimoC(c,1) = min(v{c}(tV{c}>=5,3)); %#ok<AGROW>
end
assert(maxQ(3) <= 0.001, 'Só curtailment registrou Q diferente de zero após 5 s. Confira a posição do switch no início da rodada.');
assert(picoP(3) <= 270.001, 'Só curtailment ultrapassou o teto de 270 kW.');
resumo = table(nomes(:),picoP,maxQ,energiaCortada,minimoC,picoS, ...
    'VariableNames',{'Cenario','PicoEntregue_kW','MaxAbsQ_kvar','Corte_kWh','MinFaseC_pu','PicoS_kVA'});
disp(resumo);
comum = tP{1} >= tP{3}(1) & tP{1} <= tP{3}(end);
assert(nnz(comum)>1,'Os registros de potência P e só curtailment não têm intervalo comum.');
pSoCorte = alinhar(tP{3},p{3},tP{1}(comum),'P675 só curtailment');
fprintf('Maior diferença absoluta de potência entre P e só curtailment: %.6g kW\n', ...
    max(abs(p{1}(comum)-pSoCorte)));

if ~isfolder(pasta), mkdir(pasta); end
writetable(resumo,fullfile(pasta,'Resumo_tres_cenarios.csv'));

fig = figure('Color','w','Position',[80 60 1240 610]);
painel = tiledlayout(fig,1,1,'TileSpacing','compact','Padding','compact');
ax = nexttile(painel);
solar = pq.perfilFV;
disponivel = plot(ax,solar(:,1)/3600,-solar(:,2)/1000, ...
    'Color',[.28 .28 .28],'LineWidth',2.2);
curvas(ax,tP,p,nomes,cores,estilos);
formatar(ax,'Potência ativa (kW)');
limiteSuperior = max(300,50*ceil(max(-solar(:,2)/1000)/50));
ylim(ax,[0 limiteSuperior]);
yticks(ax,0:50:limiteSuperior);
title(ax,'Geração fotovoltaica disponível e entregue');
box(ax,'on');

ordem = {'Disponível — referência escalonada','Entregue — prioridade P', ...
    'Entregue — prioridade Q','Entregue — só curtailment'};
legenda = gobjects(1,numel(ordem));
legenda(1) = disponivel;
for k = 1:numel(nomes)
    legenda(k+1) = findobj(ax,'Type','line','DisplayName',nomes{k});
end
legend(ax,legenda,ordem,'Location','southoutside');
xlabel(painel,'Hora do perfil ONS');
destino = fullfile(pasta,'01_geracao_FV');
savefig(fig,[destino '.fig']);
exportgraphics(fig,[destino '.png'],'Resolution',300);

[fig,painel] = novaFigura(2,1);
ax = nexttile(painel);
curvas(ax,tC,corte,nomes,cores,estilos);
formatar(ax,'Potência cortada (kW)');
legend(ax,'Location','best');
ax = nexttile(painel);
curvas(ax,tC,energia,nomes,cores,estilos);
formatar(ax,'Energia cortada (kWh)');
salvar(fig,painel,pasta,'02_curtailment');

[fig,painel] = novaFigura(1,1);
ax = nexttile(painel);
curvas(ax,tQ,q,nomes,cores,estilos);
formatar(ax,'Comando reativo fornecido (kvar)');
legend(ax,'Location','best');
salvar(fig,painel,pasta,'03_reativos');

[fig,painel] = novaFigura(3,2);
for f = 1:3
    for coluna = 1:2
        ax = nexttile(painel);
        tf = cellfun(@(t) t(t>=5),tV,'UniformOutput',false);
        vf = cellfun(@(t,y) y(t>=5,f),tV,v,'UniformOutput',false);
        curvas(ax,tf,vf,nomes,cores,estilos);
        formatar(ax,'Tensão (pu)');
        if coluna == 1
            yline(ax,0.93,'k-','0,93 pu','HandleVisibility','off');
            yline(ax,1.05,'k-','1,05 pu','HandleVisibility','off');
            lim = [min([0.93; vertcat(vf{:})]),max([1.05; vertcat(vf{:})])];
            ylim(ax,lim+[-.005 .005]);
            title(ax,[fases{f} ' | Faixa adequada']);
            if f==1, legend(ax,'Location','best'); end
        else
            if f==3
                yline(ax,0.93,'k-','0,93 pu','HandleVisibility','off');
            end
            ytickformat(ax,'%.5f');
            title(ax,[fases{f} ' | Escala ampliada']);
        end
    end
end
salvar(fig,painel,pasta,'04_tensoes_fases');

[fig,painel] = novaFigura(3,1);
pares = [2 1; 1 3; 2 3];
for k = 1:3
    a = pares(k,1); b = pares(k,2);
    t = tV{a};
    sel = t>=max(5,tV{b}(1)) & t<=tV{b}(end);
    assert(nnz(sel)>1,'As séries de tensão não têm intervalo comum.');
    delta = v{a}(sel,:) - alinhar(tV{b},v{b},t(sel),'V675');
    ax = nexttile(painel);
    tp = t(sel);
    idx = indicesPlot(tp);
    plot(ax,tp(idx)/3600,delta(idx,:),'LineWidth',1.15);
    yline(ax,0,'k-','HandleVisibility','off');
    formatar(ax,'Diferença de tensão (pu)');
    title(ax,[nomes{a} ' menos ' nomes{b}]);
    if k==1, legend(ax,fases,'Location','best'); end
end
salvar(fig,painel,pasta,'05_variacao_tensao');

[fig,painel] = novaFigura(2,1);
ax = nexttile(painel);
plot(ax,solar(:,1)/3600,-solar(:,2)/1000,'LineWidth',1.3);
formatar(ax,'FV disponível (kW)');
title(ax,'Perfil solar escalonado');
ax = nexttile(painel);
d = pq.perfilCarga;
plot(ax,d(:,1)/3600,d(:,2)*pq.Ppico680_W/1000,'LineWidth',1.3);
formatar(ax,'Demanda ativa (kW)');
title(ax,'Carga variável na barra 680');
salvar(fig,painel,pasta,'06_perfis_ONS');

[fig,painel] = novaFigura(3,1);
limInf = min([0; vertcat(pPQ{:}); vertcat(qPQ{:})]);
limSup = max([1; picoS; Snom_kVA]);
margem = 0.045*(limSup-limInf);
for c = 1:3
    ax = nexttile(painel);
    idx = indicesPlot(tPQ{c});
    hora = tPQ{c}(idx)/3600;
    hold(ax,'on');
    % S primeiro para que P continue visível quando S = |P|.
    hS = plot(ax,hora,sPQ{c}(idx),'Color',[.10 .54 .33],'LineWidth',2.8);
    hP = plot(ax,hora,pPQ{c}(idx),'Color',[0 .35 .70],'LineWidth',1.25);
    hQ = plot(ax,hora,qPQ{c}(idx),'Color',[.85 .33 .10],'LineWidth',1.5);
    if ~isempty(Snom_kVA)
        yline(ax,Snom_kVA,'Color',[.35 .35 .35],'LineStyle','-', ...
            'Label',sprintf('Limite do inversor: %g kVA',Snom_kVA), ...
            'HandleVisibility','off');
    end
    formatar(ax,'Potência (kW, kvar, kVA)');
    ylim(ax,[limInf-margem limSup+margem]);
    title(ax,sprintf('%s | pico de S: %.3f kVA',nomes{c},picoS(c)));
    if c==1
        legend(ax,[hP hQ hS],{'P entregue (kW)','Q injetado (kvar)','S calculada (kVA)'}, ...
            'Location','northoutside','Orientation','horizontal');
    end
end
title(painel,'Potências da FV na barra 675');
salvar(fig,painel,pasta,'07_potencia_aparente');
fprintf('Gráficos salvos em %s\n',pasta);
end

function arquivo = selecionar(titulo)
[nome,pasta] = uigetfile('*.mat',titulo);
assert(~isequal(nome,0),'Seleção cancelada.');
arquivo = fullfile(pasta,nome);
end

function [fig,painel] = novaFigura(linhas,colunas)
fig = figure('Color','w','Position',[80 60 1240 280*linhas+110]);
painel = tiledlayout(fig,linhas,colunas,'TileSpacing','compact');
end

function curvas(ax,tempo,y,nomes,cores,estilos)
hold(ax,'on');
for c = 1:3
    idx = indicesPlot(tempo{c});
    plot(ax,tempo{c}(idx)/3600,y{c}(idx),'Color',cores(c,:), ...
        'LineStyle',estilos{c},'DisplayName',nomes{c},'LineWidth',1.25);
end
end

function salvar(fig,painel,pasta,nome)
xlabel(painel,'Hora do dia');
destino = fullfile(pasta,nome);
savefig(fig,[destino '.fig']);
exportgraphics(fig,[destino '.png'],'Resolution',300);
end
function [tempo, valores] = lerSerie(resultado, nome, canais)
if isstruct(resultado)
    serie = resultado.(nome);
else
    serie = resultado.get(nome);
end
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
