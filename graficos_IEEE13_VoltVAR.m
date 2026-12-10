%% IEEE 13 barras: comparacao dos ensaios com e sem Volt-VAR
% MATLAB R2021b ou posterior. Execute este arquivo pelo botao Run.
% Nao altera o modelo, as cargas ou o workspace de inicializacao do feeder.
% Selecione os arquivos DEFINITIVOS de nuvem, primeiro sem e depois com controle.
% Cenario confirmado: cargas = 3 vezes a referencia ONS de 12/09/2026, 12h;
% fonte original com amplitudes e angulos individuais por fase.
% P/Q da FV: convencao de carga nos arquivos; sinal invertido nos graficos.
% V675 ja esta em pu. VabcFV/IabcFV sao fasores de pico em V e A.

inicioAnalise = 5; % s: exclui o transitorio inicial dos indicadores
exportar = true;  % PNG 300 dpi, PDF vetorial e FIG editavel
rotuloCenario = 'IEEE 13 barras — cargas 3x referencia ONS, fonte original';

[nomeSem,pastaSem] = uigetfile('*.mat','Selecione SEM controle — nuvem');
if isequal(nomeSem,0), return; end
[nomeCom,pastaCom] = uigetfile('*.mat','Selecione COM controle — nuvem');
if isequal(nomeCom,0), return; end
sem = preparar(load(fullfile(pastaSem,nomeSem)));
com = preparar(load(fullfile(pastaCom,nomeCom)));
assert(~strcmp(fullfile(pastaSem,nomeSem),fullfile(pastaCom,nomeCom)), ...
    'Selecione dois arquivos distintos.');
assert(max(abs(sem.q)) < 1e-3,'O arquivo SEM controle apresenta Q diferente de zero.');
assert(max(abs(com.q)) > 1,'O arquivo COM controle nao apresenta atuacao de Q.');
assert(isequal(sem.perfil,com.perfil),'Os perfis FV dos dois ensaios sao diferentes.');
fimAnalise = min([sem.tv(end),com.tv(end),sem.tp(end),com.tp(end)]);
assert(fimAnalise > inicioAnalise,'Intervalo de analise insuficiente.');
intervalo = [inicioAnalise fimAnalise];
cores = [0 0.4470 0.7410; 0.8500 0.3250 0.0980];
figuras = gobjects(6,1);
nomesFiguras = {'01_resumo','02_tensoes_fases','03_apoio_tensao', ...
    '04_capacidade_inversor','05_correntes','06_desequilibrio'};

% 1. Resumo: sequencia positiva, potencia ativa e reativa
figuras(1) = novaFigura(rotuloCenario);
tiledlayout(3,1,'TileSpacing','compact');
nexttile; comparar(sem.tv,sem.v1,com.tv,com.v1,cores,intervalo);
ylabel('V_1 (pu)'); title(rotuloCenario);
nexttile; comparar(sem.tp,-sem.p/1000,com.tp,-com.p/1000,cores,intervalo);
ylabel('P gerada (kW)');
nexttile; comparar(sem.tq,-sem.q/1000,com.tq,-com.q/1000,cores,intervalo);
ylabel('Q fornecida (kvar)'); xlabel('Tempo (s)');

% 2. Tensoes individuais por fase
figuras(2) = novaFigura('Tensoes por fase — barra 675');
tiledlayout(3,1,'TileSpacing','compact');
fases = {'A','B','C'};
for idxFase = 1:3
    nexttile;
    comparar(sem.tf,sem.vfase(:,idxFase),com.tf,com.vfase(:,idxFase),cores,intervalo);
    ylabel('Tensao (pu)'); title(['Barra 675 — fase ' fases{idxFase}]);
end
xlabel('Tempo (s)');

% 3. Diferenca de tensao com - sem controle, na mesma base de tempo
tComparacao = com.tv(com.tv >= inicioAnalise & com.tv <= fimAnalise);
deltaV1 = interp1(com.tv,com.v1,tComparacao) - interp1(sem.tv,sem.v1,tComparacao);
deltaFases = interp1(com.tf,com.vfase,tComparacao) - interp1(sem.tf,sem.vfase,tComparacao);
figuras(3) = novaFigura('Apoio de tensao proporcionado pelo Volt-VAR');
tiledlayout(2,1,'TileSpacing','compact');
nexttile; plot(tComparacao,deltaV1,'LineWidth',1.5); grid on;
xlim(intervalo); ylabel('\Delta V_1 (pu)'); title('Com controle menos sem controle');
nexttile; plot(tComparacao,deltaFases,'LineWidth',1.5); grid on;
xlim(intervalo); ylabel('\Delta V por fase (pu)'); xlabel('Tempo (s)');
legend(fases,'Location','best');

% 4. Potencia aparente e capacidade reativa disponivel (prioridade para P)
Snom = 330e3; Qnom = 150e3;
qNoTempoP = interp1(com.tq,com.q,com.tp,'linear');
sAplicada = hypot(com.p,qNoTempoP);
qDisponivel = min(Qnom,sqrt(max(Snom^2-com.p.^2,0)));
figuras(4) = novaFigura('Capacidade aparente da FV');
tiledlayout(2,1,'TileSpacing','compact');
nexttile; plot(com.tp,sAplicada/1000,'LineWidth',1.5); hold on;
yline(Snom/1000,'--','330 kVA','HandleVisibility','off'); grid on;
xlim(intervalo); ylabel('S (kVA)'); title('Potencia aparente calculada a partir de P e Q');
nexttile; plot(com.tp,abs(qNoTempoP)/1000,'LineWidth',1.5); hold on;
plot(com.tp,qDisponivel/1000,'--','LineWidth',1.5); grid on;
xlim(intervalo); ylabel('|Q| (kvar)'); xlabel('Tempo (s)');
legend('Q aplicada','Q disponivel','Location','best');

% 5. Correntes RMS da FV: arquivos contem fasores de pico
figuras(5) = novaFigura('Correntes RMS da FV');
tiledlayout(3,1,'TileSpacing','compact');
for idxFase = 1:3
    nexttile;
    comparar(sem.ti,abs(sem.i(:,idxFase))/sqrt(2), ...
        com.ti,abs(com.i(:,idxFase))/sqrt(2),cores,intervalo);
    ylabel('I RMS (A)'); title(['FV — fase ' fases{idxFase}]);
end
xlabel('Tempo (s)');

% 6. Desequilibrio de tensao: 100*|V2|/|V1| nos terminais da FV
% VabcFV preserva os angulos; nao calcular sequencias com magnitudes V675.
figuras(6) = novaFigura('Desequilibrio de tensao — terminais FV');
comparar(sem.tabc,sem.des,com.tabc,com.des,cores,intervalo);
ylabel('100 |V_2| / |V_1| (%)'); xlabel('Tempo (s)');
title('Desequilibrio por componentes simetricas — terminais da FV');

% Indicadores: todos calculados para t >= 5 s e ate o fim comum dos ensaios
casos = {sem,com};
minV1=zeros(2,1); maxV1=minV1; finalV1=minV1; picoQ=minV1;
minF=zeros(2,3); maxF=minF; maxDes=minV1;
for idxCaso=1:2
    d=casos{idxCaso};
    mv=d.tv>=inicioAnalise & d.tv<=fimAnalise;
    mf=d.tf>=inicioAnalise & d.tf<=fimAnalise;
    mq=d.tq>=inicioAnalise & d.tq<=fimAnalise;
    md=d.tabc>=inicioAnalise & d.tabc<=fimAnalise;
    minV1(idxCaso)=min(d.v1(mv)); maxV1(idxCaso)=max(d.v1(mv));
    finalV1(idxCaso)=interp1(d.tv,d.v1,fimAnalise);
    minF(idxCaso,:)=min(d.vfase(mf,:),[],1);
    maxF(idxCaso,:)=max(d.vfase(mf,:),[],1);
    picoQ(idxCaso)=max(abs(d.q(mq)))/1000;
    maxDes(idxCaso)=max(d.des(md));
end
resumo = table({'Sem controle';'Com Volt-VAR'},minV1,maxV1,finalV1, ...
    minF(:,1),maxF(:,1),minF(:,2),maxF(:,2),minF(:,3),maxF(:,3),picoQ,maxDes, ...
    'VariableNames',{'Cenario','V1_min_pu','V1_max_pu','V1_final_pu', ...
    'VA_min_pu','VA_max_pu','VB_min_pu','VB_max_pu','VC_min_pu','VC_max_pu', ...
    'Q_pico_kvar','Desequilibrio_max_pct'});
disp(resumo);
fprintf('Ganho dos minimos de V1: %.8f pu\n',minV1(2)-minV1(1));
fprintf('Intervalo comum dos indicadores: %.3f a %.3f s\n',intervalo);
maskS=com.tp>=inicioAnalise & com.tp<=fimAnalise;
fprintf('S maxima com controle: %.3f kVA (limite 330 kVA)\n',max(sAplicada(maskS))/1000);

if exportar
    pastaSaida=fullfile(pastaCom,['graficos_IEEE13_' datestr(now,'yyyymmdd_HHMMSSFFF')]);
    mkdir(pastaSaida);
    for idxFigura=1:numel(figuras)
        base=fullfile(pastaSaida,nomesFiguras{idxFigura});
        exportgraphics(figuras(idxFigura),[base '.png'],'Resolution',300);
        exportgraphics(figuras(idxFigura),[base '.pdf'],'ContentType','vector');
        savefig(figuras(idxFigura),[base '.fig']);
    end
    writetable(resumo,fullfile(pastaSaida,'indicadores.csv'));
    save(fullfile(pastaSaida,'indicadores.mat'),'resumo','inicioAnalise', ...
        'fimAnalise','nomeSem','nomeCom','pastaSem','pastaCom','rotuloCenario');
    fprintf('Graficos e indicadores salvos em:\n%s\n',pastaSaida);
end

%% Funcoes locais
function d=preparar(raw)
    obrigatorios={'V675','V1_675','VabcFV','IabcFV','medidasFV','perfilFV'};
    for idxCampo=1:numel(obrigatorios)
        assert(isfield(raw,obrigatorios{idxCampo}), ...
            'Arquivo sem o registro %s.',obrigatorios{idxCampo});
    end
    [d.tv,d.v1]=lerSinal(raw.V1_675,1);
    [d.tf,d.vfase]=lerSinal(raw.V675,3);
    [d.tp,d.p]=lerSinal(raw.medidasFV.Active_power_P__W_,1);
    [d.tq,d.q]=lerSinal(raw.medidasFV.Reactive_power_Q__var_,1);
    [d.ti,d.i]=lerSinal(raw.IabcFV,3);
    [d.tabc,d.vabc]=lerSinal(raw.VabcFV,3);
    d.perfil=raw.perfilFV;
    operadorSeq=exp(1j*2*pi/3);
    pos=(d.vabc(:,1)+operadorSeq*d.vabc(:,2)+operadorSeq^2*d.vabc(:,3))/3;
    neg=(d.vabc(:,1)+operadorSeq^2*d.vabc(:,2)+operadorSeq*d.vabc(:,3))/3;
    d.des=100*abs(neg)./max(abs(pos),eps);
end

function [t,x]=lerSinal(s,nCanais)
    assert(isa(s,'timeseries'),'Registro deve ser timeseries.');
    t=double(s.Time(:));
    x=squeeze(s.Data);
    if nCanais==1
        x=x(:);
    elseif size(x,1)~=numel(t) && size(x,2)==numel(t)
        x=x.'; % transposicao sem conjugacao de fasores
    end
    assert(size(x,1)==numel(t) && size(x,2)==nCanais, ...
        'Dimensao inesperada: esperado numero de amostras x %d.',nCanais);
    assert(all(isfinite(t)) && all(isfinite(x(:))),'Registro contem NaN ou Inf.');
    [t,idxUnico]=unique(t,'last'); x=x(idxUnico,:);
    assert(numel(t)>1,'Registro insuficiente para comparacao.');
end

function f=novaFigura(nome)
    f=figure('Color','w','Name',nome,'NumberTitle','off', ...
        'Position',[100 80 1000 750]);
end

function comparar(ts,ys,tc,yc,cores,limites)
    plot(ts,ys,'Color',cores(1,:),'LineWidth',1.5); hold on;
    plot(tc,yc,'Color',cores(2,:),'LineStyle','--','LineWidth',1.5);
    grid on; xlim(limites);
    legend('Sem controle','Com Volt-VAR','Location','best');
end
