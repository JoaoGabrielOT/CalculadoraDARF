# Resultado por dia Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development ou executing-plans. Steps em checkbox.

**Goal:** cartão "Resultado por dia" na Apuração, com o lucro realizado (após taxas, antes do imposto) agrupado por dia do mês e os totais.

**Architecture:** função pura que agrupa `Apuracao.ops` (lista de `Operacao`) por `data`; um widget de cartão (versões expandida e sliver, como `ListaVendas`) que lê `ControleApuracao.visao.apuracao.ops` e é inserido entre `ListaAtivos` e `ListaVendas` em `listasApuracao` e `listasSliversApuracao` (`app/lib/app/telas/apuracao/tela_apuracao.dart:435-445`).

**Tech Stack:** Flutter/Dart, provider, kit de controles (`app/lib/app/componentes/controles.dart`), `CoresApp`.

**Spec:** `docs/superpowers/specs/2026-11-30-resultado-por-dia-design.md`

## Global Constraints
- Valor do dia = soma de `Operacao.liquido` das operações daquele `data` (o mesmo número da lista "Vendas do mês"); nada de imposto.
- Day trade do dia: alguma operação com `dt == true` ou `(qtdDt ?? 0) > 0`.
- Cores: `cores.alta` (> 0), `cores.queda` (< 0), `cores.textoSuave` (= 0), via `corVariacao` quando couber; formato de moeda e data com os formatadores já usados na Apuração (`app/lib/app/regras/apresentacao.dart` e `nucleo`).
- Textos exatos: título "Resultado por dia"; vazio "Nenhuma venda neste mês."; rodapé "Total do mês", "N dia(s) no azul · N no vermelho", "Melhor dia DD/MM +R$ x · Pior dia DD/MM −R$ y"; linha "N venda(s)" e " · day trade".
- Nunca commitar `app/lib/nucleo/armazenamento_chave_valor.dart`, `app/test/app/telas/formularios/form_saldo_test.dart`, `app/windows/flutter/generated_*`.
- `flutter analyze` limpo; `flutter test --exclude-tags vivo` verde.

## Review Focus
1. Mês com vendas só positivas (sem pior dia negativo): rodapé não mostra "Pior dia" igual ao melhor nem "0 no vermelho" estranho — omitir o que não faz sentido (um dia só: sem melhor/pior).
2. Venda parcial do mesmo lote em dias diferentes conta em cada dia certo; várias vendas no mesmo dia somam.
3. Arredondamento: total do mês = soma dos dias exibidos (centavos), sem diferença de 0,01.
4. Visão de amigo e troca de mês atualizam o cartão.
5. Celular 360 px: linha não estoura com valores grandes (ex.: −R$ 12.345,67) e "day trade".

---

### Task 1: agrupamento puro
**Files:** Create `app/lib/app/regras/resultado_dia.dart`; Test `app/test/app/regras/resultado_dia_test.dart`.
**Produces:**
- `class ResultadoDia { final String data; final double liquido; final int vendas; final bool dayTrade; final List<Operacao> ops; }`
- `class ResumoDias { final List<ResultadoDia> dias; final double total; final int positivos; final int negativos; final ResultadoDia? melhor; final ResultadoDia? pior; }` — `melhor`/`pior` nulos com menos de 2 dias; `pior` nulo se nenhum dia negativo; `melhor` nulo se nenhum dia positivo.
- `ResumoDias resumirPorDia(List<Operacao> ops)` — dias em ordem crescente de data; `vendas` = número de operações do dia; `total` = soma dos `liquido` arredondados a centavos dia a dia.
- [ ] Testes: lista vazia; 1 dia; vários dias fora de ordem; mesma data soma; dia zero; só positivos (pior nulo); day trade por `dt` e por `qtdDt`; total = soma dos dias arredondados.
- [ ] Ver falhar; implementar; ver passar; commit.

### Task 2: cartão na Apuração
**Files:** Create `app/lib/app/telas/apuracao/resultado_dias.dart` (widget `ResultadoPorDia({bool sliver = false})`); Modify `tela_apuracao.dart` (inserir entre `ListaAtivos` e `ListaVendas` nas duas listas, com o mesmo espaçamento); Test `app/test/app/telas/apuracao/resultado_dias_test.dart`; goldens da Apuração afetados.
**Consumes:** `resumirPorDia` (Task 1); `ControleApuracao.visao` como em `ListaVendas`.
- [ ] Testes de widget: título; uma linha por dia com valor e "N venda(s)"; " · day trade"; rodapé com total/positivos/negativos/melhor/pior conforme a Review Focus; vazio "Nenhuma venda neste mês."; tocar num dia mostra as vendas dele (ticker, qtd, resultado) e tocar de novo recolhe; sem `visao` não desenha nada.
- [ ] Implementar no visual dos cartões existentes (mesmo raio, borda, tipografia de `ListaVendas`), sem tabela horizontal; celular e PC.
- [ ] Rodar a suíte; regenerar só os goldens que mudarem por causa do cartão novo e abrir 3 com Read (celular, PC, tema Carteira).
- [ ] Commit.
