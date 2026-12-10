casos = {V675_semControle, V675_comControle};
nomes = {'Sem controle', 'Com Volt-VAR'};

for k = 1:2
    v = casos{k};
    [~, i20] = min(abs(v.Time - 20));
    [~, i90] = min(abs(v.Time - 90));

    fprintf('\n%s\n', nomes{k});
    disp('Tensoes durante a nuvem, em 90 s (pu):')
    disp(v.Data(i90,:))
    disp('Queda entre 20 e 90 s (pu):')
    disp(v.Data(i20,:) - v.Data(i90,:))
end