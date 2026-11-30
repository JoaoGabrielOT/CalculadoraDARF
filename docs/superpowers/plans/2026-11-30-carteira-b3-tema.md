# Carteira B3 + tema Carteira Implementation Plan

> **For agentic workers:** duas frentes paralelas em worktrees (`frente-carteira-nome`, `frente-tema`). Spec: `docs/superpowers/specs/2026-11-30-carteira-b3-tema-design.md`.

## Global Constraints
- NÃO mudar os identificadores listados na spec ("O que NÃO muda"); o teste `pasta_dados_windows_test.dart` trava ProductName/CompanyName.
- Nunca commitar `app/lib/nucleo/armazenamento_chave_valor.dart`, `app/test/app/telas/formularios/form_saldo_test.dart`, `app/windows/flutter/generated_*`, `google-services.json`.
- `flutter analyze` limpo e `flutter test --exclude-tags vivo` verde antes de entregar. TDD.

## Review Focus
1. Quem já tinha tema salvo continua com ele; quem não tinha cai no Carteira.
2. Contraste AA no tema Carteira (texto sobre cartão/fundo, texto do botão sobre o caramelo, verde/vermelho sobre o cartão).
3. Instalador: atalhos "Calculadora DARF" e "Radar B3" somem; "Carteira B3" aparece; pasta e dados iguais.
4. Ícone adaptativo com margem (frente 2/3) e mono legível.
5. Concordância feminina ("a Carteira B3") em todos os textos.

### Frente A: nome e ícone (`frente-carteira-nome`)
Files: os da 2.15.0 que hoje dizem "Radar B3" (use `git grep -n "Radar B3"`), `app/tool/renderizar_marca.py` (caminhos para `docs/marca/carteira-b3*.svg`), PNGs/ICO gerados, `ic_notificacao.xml`, `app/instalador/CalculadoraDARF.iss`, `app/ci/testar_instalador.ps1`, `web_servidor/api/auth/retorno.js` + teste, `ferramentas/referencias/google_pedidos.py` + `app/test/referencias/google_pedidos.json`.
- [ ] Testes primeiro (títulos, PWA, entrada web, instalador, ícones).
- [ ] Trocar textos; regerar ícones; vetor da notificação.
- [ ] NÃO regenerar goldens de tema (deixe para a integração); regenere apenas os goldens que falharem por causa do nome.

### Frente B: tema Carteira (`frente-tema`)
Files: `app/lib/app/tema/tema_visual.dart`, `app/lib/app/tema/temas.dart`, `app/lib/app/servicos/api.dart` (padrão de `Preferencias`), testes de tema/preferências, `app/test/app/goldens/telas_golden_test.dart` (variante carteira) e os goldens novos `*_carteira_*`.
- [ ] Testes primeiro: `daChave(null)`/desconhecida → carteira; `Preferencias().tema == carteira`; chave salva 'automatico'/'claro' etc. preservada; `temaDe(carteira)` usa as cores da spec; Configurações lista Carteira primeiro.
- [ ] Implementar e gerar os goldens novos da variante carteira; conferir visualmente (contraste, nada ilegível).
- [ ] Não tocar em textos com o nome do app.

### Integração e release
- [ ] `integrador`: merge A, depois B; regenerar os goldens que falharem por causa da combinação (nome + tema) e conferir.
- [ ] `revisor` (opus); correções; `lancador` 2.16.0 (notas: nome Carteira B3, ícone, tema Carteira padrão).
