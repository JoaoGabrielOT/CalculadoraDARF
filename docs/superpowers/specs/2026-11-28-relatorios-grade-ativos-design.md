# Relatórios: grade de cards dos ativos — design curto

## Intenção
Hoje, na tela de um relatório, depois do "Resumo por ativo" vêm os relatórios completos de cada ativo, um depois do outro. Com muitos ativos (22 ou mais), a tela fica longa demais. O dono pediu "um block box de cards dos relatórios": clicar no card do ativo abre o relatório daquele ativo.

## Decisões do dono
- **Grade:** os relatórios de cada ativo viram uma grade de cards compactos.
- **Colunas:** 3 no celular (360 px). No PC o número de colunas se adapta à largura, com cada card de pelo menos ~200 px.
- **Abrir:** tocar no card abre o relatório completo daquele ativo.

## Abordagens
1. **Expandir dentro da grade:** descartada. Empurra os outros cards e quebra as colunas, principalmente com 3 colunas no celular.
2. **Abrir à parte:** escolhida. No celular abre em tela cheia, com "voltar". No PC abre numa janela grande sobre a tela. Nos dois casos, setas ‹ › passam para o ativo anterior ou o próximo, na ordem e com os filtros que estiverem valendo.

## Comportamento
- **Ordem e filtros:** a ordem é a de hoje (`ordenarParaExibicao`: destaques primeiro, depois positivas, mistas, neutras e negativas). A busca e os filtros da barra valem para a grade. Sem resultado, aparece a mensagem de vazio de hoje.
- **Card no celular** (cerca de 100 px de largura):
  - ticker em negrito, com a estrela se o ativo estiver em destaque;
  - variação do dia ▲/▼ colorida;
  - selo da leitura (Positiva / Mista / Neutra / Negativa) chapado, com a cor da leitura;
  - nada é cortado sem reticências.
- **Card no PC:** o mesmo do celular mais o nome da empresa (1 linha, com reticências), o último preço e o consenso dos especialistas ("Maioria compra", "Opiniões divididas", "Sem análise").
- **Relatório aberto:**
  - é o `CartaoAtivo` de hoje, com as abas Relatório e Gráficos e a seção de especialistas. Os gráficos continuam carregando só ao tocar na aba;
  - título com ticker e empresa;
  - ‹ › desabilitados nas pontas;
  - no PC, Esc fecha e as setas do teclado ← → navegam.
- **Destaque visual:** o card em destaque mantém a mesma marcação de "Sinais mais favoráveis" de hoje (borda ou estrela), sem cor nova.
- **Kit:** a grade usa o kit de controles (`Selo`, `BotaoIcone` para ‹ › e fechar, com tooltips "Ativo anterior", "Próximo ativo" e "Fechar").

## Testes
- grade com 3 colunas a 360 px e várias colunas a 1366 px, todas com a mesma largura;
- card com os campos certos no celular e no PC;
- filtros e busca reduzem a grade;
- tocar abre o ativo certo;
- ‹ › navegam e ficam desabilitados nas pontas;
- voltar ou fechar retorna à grade;
- sem overflow a 360, 840 e 1366;
- goldens `relatorios_*` regenerados e conferidos.

## Fica a cargo de quem implementa
Espaçamentos, a altura do card (uniforme dentro da linha) e a animação de abrir.
