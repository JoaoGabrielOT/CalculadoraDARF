# Resultado por dia (lucro realizado) na Apuração

## Por quê
O dono quer um registro de quanto ganhou e perdeu em cada dia, com a soma. Escolheu **lucro realizado** (resultado das vendas do dia), não a variação diária da carteira.

## O que é
Um cartão novo **"Resultado por dia"** na tela de Apuração, perto da lista "Vendas do mês", seguindo o seletor de mês.

```
Resultado por dia                         10/2026
 05/10  ▲ +R$ 222,00   2 vendas
 08/10  ▼ −R$ 340,00   1 venda · day trade
 26/10  ▲ +R$  39,90   1 venda
 Total do mês   ▼ −R$ 78,10   (2 dias no azul · 1 no vermelho)
 Melhor dia 05/10 +R$ 222,00 · Pior dia 08/10 −R$ 340,00
```

- Uma linha por dia **com venda** no mês, em ordem de data; valor = soma do lucro **após taxas e corretagem, antes do imposto** (o `liquido` de cada venda/operação, o mesmo número da lista "Vendas do mês"), colorido (alta/queda do tema; zero em texto suave).
- Contagem de vendas do dia; marca "day trade" quando alguma venda do dia é day trade.
- Rodapé: total do mês (soma dos dias), dias positivos/negativos, melhor e pior dia (omitidos quando não fazem sentido, ex.: um dia só ou nenhum negativo).
- Tocar num dia expande as vendas daquele dia (ticker, quantidade, resultado).
- O cartão mostra o mês todo e não segue o filtro/busca de "Vendas do mês".
- Mês sem vendas: estado vazio curto ("Nenhuma venda neste mês.").
- Usa a apuração do mês já calculada, respeitando o método escolhido (por compra ou custo médio); funciona na visão de dados de amigo.
- Visual do kit de controles e dos cartões existentes; legível no celular (360 px) e no PC; todos os temas, incluindo Carteira.

## Fora do escopo
Acumulado do ano; variação diária não realizada da carteira; mudanças na planilha ou nos dados.

## Abordagens
1. Agrupar por data as operações da apuração do mês (escolhida): exato, bate com o DARF, sem dado novo.
2. Calcular pela aba Vendas da planilha ou pelos lançamentos do Caixa: descartada (Caixa é por liquidação D+2; planilha não é a fonte de verdade da tela).

## Para o construtor
Ponto exato de inserção na tela, nomes dos widgets e a função pura de agrupamento (testável, no núcleo ou em `app/regras/`). Versão 2.17.0.

## Ajuste 2.17.1 (pedido do dono)
- O total do mês fica rotulado como **após taxas** ("Total do mês (após taxas)") e ganha uma linha de conferência logo abaixo: "Bruto R$ X − taxas R$ Y = R$ Z", onde X é a soma de `bruto` das vendas do mês (o mesmo "Lucro bruto" do topo), Z é o total do mês e Y = X − Z (taxas B3 + corretagem), para a conta fechar no centavo.
- No PC, cada linha de dia mostra que é clicável: ao passar o mouse, o ponteiro vira a mãozinha (`SystemMouseCursors.click`) e o fundo da linha muda de cor (realce do tema); o mesmo vale para o toque no celular (efeito de toque).
