# IEEE13-VoltVAR-Curtailment

Repositório de modelos, scripts, dados de entrada e resultados de simulações de um alimentador de distribuição desequilibrado baseado no sistema IEEE de 13 barras. O projeto reúne o estudo desenvolvido no Trabalho de Conclusão de Curso **“Efeitos do Controle Volt-VAR e da Limitação da Potência Fotovoltaica em um Alimentador de Distribuição Desequilibrado”**, realizado no curso de Engenharia Elétrica da Universidade Federal de Mato Grosso do Sul (UFMS).

> **Escopo:** os três cenários de 24 horas descritos na monografia constituem o núcleo principal deste repositório. Também estão previstos experimentos complementares realizados durante o desenvolvimento, que serão identificados e documentados separadamente à medida que seus modelos, parâmetros e resultados forem conferidos.

## Objetivo

Avaliar os efeitos de um limite de potência ativa e do controle Volt-VAR sobre a geração fotovoltaica entregue e as tensões por fase em um alimentador de distribuição desequilibrado. O estudo também discute a energia não aproveitada, a capacidade aparente do equivalente fotovoltaico e os critérios de supervisão da tensão por fase.

## Sistema estudado

- **Rede:** adaptação do alimentador IEEE de 13 barras.
- **Ambiente de simulação:** MATLAB/Simulink, utilizando representação fasorial a 60 Hz.
- **Duração dos ensaios principais:** 24 horas (86.400 s).
- **Conexão fotovoltaica e medição de tensão:** barra 675.
- **Carga adicional variável:** barra 680.
- **Equivalente fotovoltaico:** capacidade aparente nominal adotada de 300 kVA.
- **Limite de potência ativa analisado:** 270 kW (90% de 300 kVA).
- **Controle Volt-VAR:** referência reativa calculada a partir da magnitude da tensão de sequência positiva.

A rede foi adaptada para observar as tensões das fases A, B e C na barra 675. O regulador entre as barras 650 e 632 foi suprimido na configuração metodológica descrita na monografia, de modo a reduzir a influência de mudanças automáticas de tap na comparação entre os cenários.

## Cenários principais

Os três cenários comparados mantêm a mesma topologia e os perfis de entrada definidos no estudo.

| Cenário | Limite adicional de P | Controle Volt-VAR | Descrição |
|---|---:|---|---|
| Prioridade P | Não | Desligado | Acompanha a potência fotovoltaica disponível, com potência reativa nula. |
| Só curtailment | 270 kW | Desligado | Limita a potência ativa a 270 kW, com potência reativa nula. |
| Prioridade Q | 270 kW | Ligado | Aplica o controle Volt-VAR e mantém o limite de potência ativa de 270 kW. |

A comparação entre **Prioridade P** e **Só curtailment** permite avaliar o efeito do limite de potência ativa. A comparação entre **Só curtailment** e **Prioridade Q** isola o efeito do Volt-VAR sob o mesmo limite ativo, desde que sejam mantidas as mesmas entradas e condições de simulação.

## Principais resultados do TCC

Para o perfil solar utilizado no estudo:

- Energia fotovoltaica disponível: **1.820,97 kWh**.
- Energia excedente ao limite de 270 kW: **21,7141 kWh**, aproximadamente **1,19%** da energia disponível.
- Duração acumulada dos episódios acima do limite: aproximadamente **131 minutos**, distribuídos em seis episódios.
- Nos dois cenários com limite de 270 kW, as séries de potência ativa na barra 675 coincidiram nas 432.001 amostras comparadas.
- Em relação ao cenário com apenas limitação de potência ativa, o Volt-VAR produziu elevações máximas de tensão fase-neutro de aproximadamente **0,78 V na fase A**, **0,91 V na fase B** e **0,87 V na fase C**.
- Às 12h, a margem da fase B até 1,05 pu foi reduzida de aproximadamente 6,74 V para 6,09 V com o suporte reativo.

Os resultados são específicos da rede adaptada, dos perfis de entrada e dos parâmetros adotados. Não devem ser interpretados, isoladamente, como comprovação de desempenho em uma rede real ou de conformidade regulatória.

## Dados e entradas

A referência solar foi construída a partir de dados do painel Energia Agora do Operador Nacional do Sistema Elétrico (ONS), para o subsistema Sudeste/Centro-Oeste, em **15 de outubro de 2026**. A série foi escalonada para a potência do equivalente fotovoltaico e interpolada linearmente conforme descrito na monografia.

A carga adicional da barra 680 utiliza um perfil diário variável, reconstruído por interpolação linear entre pontos horários. Os arquivos de entrada efetivamente utilizados em cada execução devem acompanhar o respectivo experimento, com indicação de origem, unidades, tratamento e data.

## Organização do repositório

A estrutura abaixo é uma proposta de organização. Os diretórios e arquivos serão ajustados à medida que os modelos e scripts existentes forem inventariados.

```text
IEEE13-VoltVAR-Curtailment/
├── README.md
├── CITATION.cff
├── docs/
│   └── TCC_Gabriel_Ferraz.pdf
├── models/
│   ├── principal/
│   └── complementares/
├── scripts/
│   ├── configuracao/
│   ├── controle/
│   ├── simulacao/
│   └── processamento/
├── data/
│   ├── entradas/
│   └── processados/
├── results/
│   ├── tcc/
│   └── complementares/
└── experiments/
    ├── demanda_variavel/
    ├── resolucao_temporal/
    ├── calibracao/
    ├── estabilidade/
    └── comparativos/
```

### Experimentos complementares

Além dos três cenários principais, a pasta de desenvolvimento contém arquivos e resultados associados a outras investigações, incluindo:

- variações de demanda e de resolução temporal;
- alterações da carga adicional na barra 680;
- comparações de tensão na barra 675;
- estudos envolvendo geração fotovoltaica e hidráulica;
- análises identificadas como estudos de estabilidade;
- calibração e comparação de configurações do alimentador IEEE de 13 barras.

Esses itens são apresentados como **estudos complementares em processo de organização**. A presença de um arquivo ou nome de simulação não significa, por si só, que seus parâmetros, condições de execução e resultados tenham sido validados ou que façam parte das conclusões do TCC.

## Como reproduzir

As instruções específicas de execução serão documentadas para cada modelo e experimento. Antes de executar uma simulação, confira:

1. a versão do MATLAB e do Simulink;
2. a disponibilidade dos produtos e bibliotecas exigidos pelo modelo, incluindo Specialized Power Systems quando aplicável;
3. os arquivos de entrada e o caminho esperado por cada script;
4. os parâmetros da simulação, os modos de controle e as condições iniciais;
5. a unidade, a convenção de sinais e a base das grandezas registradas.

Para comparar os cenários principais, devem ser mantidos os mesmos perfis de geração e carga, a mesma topologia e a mesma base temporal. As métricas devem ser calculadas a partir das séries temporais completas, e não apenas dos pontos reduzidos usados na geração dos gráficos.

A monografia documenta a rotina `graficos_tres_cenarios.m` para comparação dos registros e a rotina `Auxiliares/reconstruir_corte.py` para reconstrução independente da energia excedente ao limite de 270 kW. A disponibilidade e os caminhos desses arquivos devem ser conferidos na versão publicada do repositório.

## Limitações

- O modelo representa uma adaptação do alimentador IEEE de 13 barras, não uma reprodução integral de todas as condições de uma rede de distribuição real.
- A simulação fasorial a 60 Hz foi escolhida para estudar magnitudes fundamentais e comportamento diário; ela não substitui estudos eletromagnéticos transitórios (EMT).
- A entrada solar regional do ONS, escalonada para o equivalente fotovoltaico, não representa necessariamente a irradiância de uma instalação individual.
- As comparações de tensão na barra 675 não equivalem, por si só, à apuração formal dos indicadores regulatórios de qualidade do fornecimento.
- Os experimentos complementares só devem ser considerados reproduzíveis após a documentação de seus arquivos de entrada, parâmetros e procedimentos.

## Referência acadêmica

**GONÇALVES, Gabriel Ferraz.** *Efeitos do Controle Volt-VAR e da Limitação da Potência Fotovoltaica em um Alimentador de Distribuição Desequilibrado*. Trabalho de Conclusão de Curso (Bacharelado em Engenharia Elétrica) — Universidade Federal de Mato Grosso do Sul, Campo Grande, 2026.

Consulte o arquivo da monografia em `docs/`.

## Licença

A licença do repositório deve ser definida após a conferência dos direitos de distribuição dos modelos, dados e demais arquivos incorporados. A disponibilização de scripts próprios não concede automaticamente direitos sobre bibliotecas, modelos de terceiros ou bases de dados utilizadas.
