# Carteira B3: novo nome, novo ícone e tema "Carteira" como padrão

## Por quê
O dono não gostou de "Radar B3" (2.15.0) e escolheu **Carteira B3**, com um ícone de carteira de couro marrom de onde saem duas cédulas com gráficos (velas atrás, linha subindo na frente), sobre fundo marrom-escuro. Fontes em `docs/marca/carteira-b3.svg`, `carteira-b3-16.svg` (16–24 px) e `carteira-b3-mono.svg` (temático Android). Ele também quer um **tema de cores novo, condizente com o ícone, como padrão**, mantendo os temas existentes (Automático, Terminal, Claro, Moderno).

## Parte 1: nome e ícone
- Tudo que hoje mostra "Radar B3" ao usuário passa a "Carteira B3" (artigo feminino: "a Carteira B3"; ex.: "A Carteira B3 guarda os seus dados…", "Não foi possível iniciar a Carteira B3.", "Volte para a Carteira B3.", "A Carteira B3 já está aberta…", "operações da Carteira B3 com você"). Inclui: Android `android:label`, `main.cpp` (título da janela), `Runner.rc` **só o FileDescription**, instalador (AppName, grupo, atalhos, desinstalação, [Run]), `release.yml` (`name:` da release), web (`manifest.json`, `index.html`), textos do app, notificações (`appName`), `web_servidor/api/auth/retorno.js`, gerador de referências (`ferramentas/referencias/google_pedidos.py`, substituição pós-geração) e testes/goldens.
- Instalador: `[InstallDelete]` apaga os atalhos antigos "Calculadora DARF.lnk" **e** "Radar B3.lnk" (menu Iniciar e área de trabalho); `testar_instalador.ps1` cria os dois antigos e confere que somem e que "Carteira B3.lnk" existe.
- Ícone: `app/tool/renderizar_marca.py` passa a ler `docs/marca/carteira-b3*.svg`; regerar com o fluxo existente (`python app/tool/renderizar_marca.py` e `dart run tool/gerar_icones.dart`). O adaptativo continua com a frente reduzida a 2/3 (já implementado). `ic_notificacao.xml` vira a silhueta simples de uma carteira com uma nota saindo (VectorDrawable 24 dp branco, sem mask).

## Parte 2: tema "Carteira" (padrão)
- Novo valor `TemaVisual.carteira` (chave `'carteira'`, rótulo `'Carteira'`), listado **primeiro** em Configurações.
- **Padrão:** `TemaVisual.daChave` com chave ausente/desconhecida devolve `carteira`, e `Preferencias.tema` padrão é `carteira`. Quem escolheu outro tema explicitamente (chave salva em `Config.extras['tema_visual']`) continua com ele, inclusive "automatico".
  - Migração única: `tema_visual == 'automatico'` sem o marcador `Config.extras['tema_escolhido'] == true` (o Automático era o padrão até a 2.15) é lido como `carteira`. O marcador só é gravado quando o tema salvo muda de fato (o serviço compara com o tema em vigor); mexer em notícias ou na ordem do radar não o grava. Qualquer outra chave salva vale como está.
- Tema escuro de couro, a partir do ícone (o implementador pode ajustar para contraste AA, mantendo o caráter):
  - fundo `#1A120C`, cartão `#241912`, borda do cartão `#3D2B1F`, linha `#2E2118`;
  - texto `#F3E9DA` (creme das cédulas), texto suave `#B9A48C`;
  - alta `#4CC764`, queda `#F0645A`, aviso `#E0A53B`;
  - destaque (botão principal) caramelo/conhaque `#C98B4F` com texto escuro `#1A120C`; nav ativo e chip ativo em caramelo claro `#E8B27A`;
  - borda de campo `#7A6250`; logoFundo creme translúcido;
  - superfícies Material em degraus de `#140E09` a `#34261B`.
- Goldens: o teste de telas ganha a variante `carteira` (celular e PC) como os outros temas.
- `AppFalhaInicial` e o tema "Automático" ficam como estão.

## O que NÃO muda
Os mesmos identificadores da 2.15.0: `applicationId`, nomes `CalculadoraDARF.exe/.apk`, repositório, `ProductName`/`CompanyName` do `Runner.rc` (pasta de dados; travado por teste), AppId/pasta/exe do Inno, `%APPDATA%\JoaoGabrielOT\Calculadora DARF`, AUMID, `nomePlanilha`, pasta "Calculadora DARF - Relatórios", User-Agent, versão Python. A aba continua "Meu radar".

## Abordagens
1. Tema novo como padrão só para quem não escolheu (escolhida): respeita quem já escolheu um tema.
2. Forçar o tema novo em todos na primeira abertura da 2.16.0: descartada, sobrescreve a escolha dos amigos.

Versão 2.16.0.
