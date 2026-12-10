save('comparacao_fonte095_VoltVAR.mat', ...
     'V675_comControle', 'V675_semControle');

figure;
tiledlayout(3,1);
for fase = 1:3
    nexttile;
    plot(V675_semControle.Time, ...
         V675_semControle.Data(:,fase),'--');
    hold on;
    plot(V675_comControle.Time, ...
         V675_comControle.Data(:,fase),'-');
    grid on;
    xlim([1 180]);
    ylabel('Tensao (pu)');
    title(sprintf('Fase %c', char(64+fase)));
    if fase == 1
        legend('Sem controle','Com Volt-VAR','Location','best');
    end
end
xlabel('Tempo (s)');