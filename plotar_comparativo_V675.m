% Comparacao dos resultados enviados - MATLAB R2021b.
% Coloque os tres MAT abaixo na mesma pasta deste script.
% dados_semFV(1).mat contem o ensaio de nuvem, apesar do nome original.
pasta = fileparts(mfilename('fullpath'));
arquivos = {'dados_semFV.mat','dados_constante.mat','dados_nuvem.mat'};
rotulos = {'Sem FV','FV constante','FV com nuvem'};
estilos = {'--',':','-'};
cores = [0.32 0.38 0.44; 0.85 0.51 0.08; 0.09 0.46 0.67];
fig = figure('Color','w','Position',[100 100 950 800]);
tl = tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
for i = 1:3
    ax = nexttile;
    hold(ax,'on');
    for j = 1:3
        d = load(fullfile(pasta,arquivos{j}),'tempo','tensao_pu');
        assert(size(d.tensao_pu,2)==3,'Esperados tres canais.');
        idx = d.tempo >= 1; % exclui inicializacao, nao o evento de nuvem
        plot(ax,d.tempo(idx),d.tensao_pu(idx,i),estilos{j}, ...
            'Color',cores(j,:),'LineWidth',1.8,'DisplayName',rotulos{j});
    end
    grid(ax,'on'); xlim(ax,[0 180]); xticks(ax,0:30:180);
    ylabel(ax,'Tensao (pu)'); title(ax,sprintf('Canal %d',i));
    ax.YAxis.Exponent = 0;
    xline(ax,30,'-','Color',[0.75 0.75 0.75],'HandleVisibility','off');
    xline(ax,60,'-','Color',[0.75 0.75 0.75],'HandleVisibility','off');
    xline(ax,120,'-','Color',[0.75 0.75 0.75],'HandleVisibility','off');
    xline(ax,150,'-','Color',[0.75 0.75 0.75],'HandleVisibility','off');
    if i==1, legend(ax,'Location','best'); end
end
xlabel(ax,'Tempo (s)');
title(tl,'Tensao na barra 675 - comparacao dos cenarios');
subtitle(tl,'Carga das 12h | FV inicial: 297,53 kW | Nuvem: reducao para 20%');
exportgraphics(fig,fullfile(pasta,'comparativo_V675_MATLAB.png'),'Resolution',300);
