function resumo = demanda_24h_tcc(arquivoSolar, arquivoCarga, fatorPico, pastaSaida)
% Comparação horária da barra 675 no IEEE13 sem hidráulica.
% Uso: demanda_24h_tcc
% Seleciona os dois MATs e usa fator de pico 2.0, como nos ensaios 3 h/19 h.

if nargin < 1 || isempty(arquivoSolar)
    arquivoSolar = selecionarMAT('Selecione Simulacoes_Barra_675.mat');
end
if nargin < 2 || isempty(arquivoCarga)
    arquivoCarga = selecionarMAT('Selecione perfil_carga_ons_20261015.mat');
end
if nargin < 3 || isempty(fatorPico)
    fatorPico = 2.0;
end
if nargin < 4 || isempty(pastaSaida)
    pastaSaida = fullfile(pwd, 'graficos_demanda_24h');
end
validateattributes(fatorPico, {'numeric'}, {'scalar','real','finite','positive'});

base = load(arquivoSolar, 'fonteABC', 'perfilFV');
assert(all(isfield(base, {'fonteABC','perfilFV'})), ...
    'O MAT da rodada diária deve conter fonteABC e perfilFV.');
validateattributes(base.fonteABC, {'numeric'}, ...
    {'vector','numel',3,'real','finite','positive'});
demanda = load(arquivoCarga, 'perfilCarga');
assert(isfield(demanda, 'perfilCarga'), 'O MAT de demanda deve conter perfilCarga.');

hora = (0:23).';
fatorONS = lerPerfil(demanda.perfilCarga, 1, hora, 'perfilCarga');
fvW = lerPerfil(base.perfilFV, -1, hora, 'perfilFV');
assert(all(fatorONS > 0) && all(fvW >= 0), ...
    'Confira o sinal da geração e o fator de demanda.');
fatorCarga = fatorPico * fatorONS;

modelo = 'IEEE13_Diario_Curtailment';
load_system(modelo);
fprintf('Modelo: %s\n', get_param(modelo, 'FileName'));
assert(getSimulinkBlockHandle([modelo '/Hidro Equivalente']) == -1, ...
    'Use o IEEE13_Diario_Curtailment.slx sem o equivalente hidráulico.');

swing = caminhoBloco(modelo, 3);
chave = caminhoBloco(modelo, 144);
linha = caminhoBloco(modelo, 40);
fprintf('Comprimento atual do trecho 692–675: %s\n', get_param(linha, 'Length'));

duracao = 180;
entrada = Simulink.SimulationInput(modelo);
entrada = entrada.setModelParameter('StopTime', num2str(duracao), ...
    'ReturnWorkspaceOutputs', 'on');
entrada = entrada.setBlockParameter(swing, 'Resistance', '1e-5');
entrada = entrada.setBlockParameter(swing, 'Voltage_phases', ...
    sprintf('%s*2401.78', mat2str(reshape(base.fonteABC,1,3),15)));

% Parâmetros-base das cargas no SLX correspondem a 3*k.
% Capacitores de 611 e 675 ficam fora da escala.
grupos = {
    [1 7 12 13], {'Pabc','QLabc'};
    [11 16], {'Pabcp','QLabcp'};
    [4 9 10 37], {'ActivePower','InductivePower'}
};

cenarios = {'SemFV','PrioridadeP','PrioridadeQ'};
rotulos = {'Sem FV','Prioridade P','Prioridade Q'};
fases = {'A','B','C'};
v = NaN(24,3,3);
for h = 1:numel(hora)
    entradaHora = entrada;
    for g = 1:size(grupos,1)
        for sid = grupos{g,1}
            bloco = caminhoBloco(modelo, sid);
            for parametro = grupos{g,2}
                nome = parametro{1};
                valor = get_param(bloco, nome);
                entradaHora = entradaHora.setBlockParameter(bloco, nome, ...
                    sprintf('(%s)*%.17g', valor, fatorCarga(h)/3));
            end
        end
    end

    potencias = [0 fvW(h) fvW(h)];
    prioridades = {'1','0','1'};
    for c = 1:numel(cenarios)
        fprintf('%02d h | %s | carga %.4f | FV %.3f kW\n', ...
            hora(h), rotulos{c}, fatorCarga(h), potencias(c)/1000);
        caso = entradaHora.setBlockParameter(chave, 'Value', prioridades{c});
        p = -potencias(c);
        caso = caso.setVariable('perfilFV', [0 p 0; duracao p 0]);
        resultado = sim(caso);
        v(h,:,c) = mediaTensao(resultado.get('V675'), duracao);
    end
end

if ~isfolder(pastaSaida)
    mkdir(pastaSaida);
end
horario = table(hora, fatorONS, fatorCarga, fvW/1000, ...
    'VariableNames', {'Hora','FatorONS','FatorCarga','FVdisponivel_kW'});
for f = 1:numel(fases)
    fase = fases{f};
    for c = 1:numel(cenarios)
        horario.([fase '_' cenarios{c} '_pu']) = v(:,f,c);
    end
    horario.([fase '_EfeitoFV_P_pu']) = v(:,f,2)-v(:,f,1);
    horario.([fase '_EfeitoFV_Q_pu']) = v(:,f,3)-v(:,f,1);
    horario.([fase '_QmenosP_pu']) = v(:,f,3)-v(:,f,2);
end

[vmin, imin] = min(v,[],1);
[vmax, imax] = max(v,[],1);
faseCol = repmat(fases(:),3,1);
cenarioCol = repelem(rotulos(:),3);
abaixo = reshape(sum(v < 0.93,1),[],1);
acima = reshape(sum(v > 1.05,1),[],1);
resumo = table(faseCol, cenarioCol, vmin(:), hora(imin(:)), ...
    vmax(:), hora(imax(:)), vmax(:)-vmin(:), abaixo, acima, ...
    'VariableNames', {'Fase','Cenario','Min_pu','HoraMin','Max_pu', ...
    'HoraMax','Excursao_pu','PontosAbaixo','PontosAcima'});
writetable(horario, fullfile(pastaSaida, 'Tensoes_24h.csv'));
writetable(resumo, fullfile(pastaSaida, 'Resumo_24h.csv'));
save(fullfile(pastaSaida, 'Resultados_Demanda_24h.mat'), ...
    'horario','resumo','v','fatorPico','base','demanda');

fig = figure('Color','w','Position',[80 80 1100 780]);
paineis = tiledlayout(3,1,'TileSpacing','compact');
for f = 1:3
    ax = nexttile(paineis);
    hold(ax,'on');
    estilos = {'--o','-s','-.^'};
    for c = 1:3
        plot(ax,hora,v(:,f,c),estilos{c},'MarkerSize',3,'LineWidth',1.15);
    end
    yline(ax,0.93,'k:','0,93 pu','HandleVisibility','off');
    yline(ax,1.05,'k:','1,05 pu','HandleVisibility','off');
    title(ax,['Fase ' fases{f}]);
    ylabel(ax,'Tensão (pu)');
    grid(ax,'on');
    xlim(ax,[0 23]);
    if f == 1
        legend(ax,rotulos,'Location','best');
    end
end
xlabel(paineis,'Hora do dia');
title(paineis,'Barra 675 | pontos horários em regime');
salvar(fig,pastaSaida,'Tensoes_24h');

fig = figure('Color','w','Position',[100 100 1050 620]);
paineis = tiledlayout(2,1,'TileSpacing','compact');
ax = nexttile(paineis);
plot(ax,hora,fatorONS,'o-','LineWidth',1.2);
ylabel(ax,'Demanda / pico diário');
grid(ax,'on');
xlim(ax,[0 23]);
ax = nexttile(paineis);
plot(ax,hora,fvW/1000,'o-','LineWidth',1.2);
ylabel(ax,'FV disponível (kW)');
grid(ax,'on');
xlim(ax,[0 23]);
xlabel(paineis,'Hora do dia');
title(paineis,'Entradas ONS | Sudeste/Centro-Oeste');
salvar(fig,pastaSaida,'Demanda_e_FV_24h');

fig = figure('Color','w','Position',[100 100 1050 650]);
paineis = tiledlayout(2,1,'TileSpacing','compact');
ax = nexttile(paineis);
plot(ax,hora,v(:,:,3)-v(:,:,1),'o-','MarkerSize',3,'LineWidth',1.15);
title(ax,'Com FV em prioridade Q menos sem FV');
formatarDiferencas(ax,fases);
ax = nexttile(paineis);
plot(ax,hora,v(:,:,3)-v(:,:,2),'o-','MarkerSize',3,'LineWidth',1.15);
title(ax,'Prioridade Q menos prioridade P');
formatarDiferencas(ax,fases);
xlabel(paineis,'Hora do dia');
salvar(fig,pastaSaida,'Efeito_FV_e_Prioridades_24h');

disp(resumo)
fprintf('Fase C sem FV | queda de 03 h a 19 h: %.6f pu\n', v(4,3,1)-v(20,3,1));
fprintf('Saídas: %s\n', pastaSaida);
end

function arquivo = selecionarMAT(titulo)
[nome, pasta] = uigetfile('*.mat', titulo);
assert(~isequal(nome,0), 'Seleção cancelada.');
arquivo = fullfile(pasta,nome);
end

function valores = lerPerfil(perfil, sinal, hora, nome)
validateattributes(perfil, {'numeric'}, {'2d','real','finite'}, mfilename,nome);
assert(size(perfil,2) >= 2 && size(perfil,1) >= 2 && all(diff(perfil(:,1)) > 0), ...
    '%s precisa ter tempo em segundos crescente e uma coluna de valores.', nome);
valores = interp1(perfil(:,1), sinal*perfil(:,2), hora*3600, 'linear');
assert(all(isfinite(valores)), '%s deve cobrir as horas 0 a 23.', nome);
end

function caminho = caminhoBloco(modelo,sid)
caminho = getfullname(Simulink.ID.getHandle(sprintf('%s:%d',modelo,sid)));
end

function media = mediaTensao(serie,duracao)
t = serie.Time(:);
v = squeeze(double(serie.Data));
if ~serie.IsTimeFirst
    v = v.';
end
regime = t >= duracao-30 & t <= duracao;
assert(isequal(size(v),[numel(t) 3]) && any(regime) && ...
    abs(t(end)-duracao) <= 0.11, 'Confira o registro trifásico V675.');
trecho = v(regime,:);
assert(isreal(trecho) && all(isfinite(trecho(:))), 'V675 contém valores inválidos.');
media = mean(trecho,1);
end

function formatarDiferencas(ax,fases)
yline(ax,0,'k:','HandleVisibility','off');
ylabel(ax,'Diferença de tensão (pu)');
grid(ax,'on');
xlim(ax,[0 23]);
legend(ax,strcat('Fase ',fases),'Location','best');
end

function salvar(fig,pasta,nome)
savefig(fig,fullfile(pasta,[nome '.fig']));
exportgraphics(fig,fullfile(pasta,[nome '.png']),'Resolution',300);
end
