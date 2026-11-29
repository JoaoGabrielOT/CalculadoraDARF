# Radar B3: novo nome e novo ícone

## Por quê
O app cresceu além da calculadora de DARF (radar, relatórios, notícias, metas, amigos). O dono escolheu o nome **Radar B3** (depois de duas batalhas de nomes com agentes) e o ícone **r6-a** (time de 5 designers + diretor): radar verde com cifrão branco no centro, ponto âmbar e ecos. Fontes em `docs/marca/` (`radar-b3.svg`, `radar-b3-16.svg`, `radar-b3-mono.svg`).

## O que muda (visível ao usuário)
- Nome exibido: Android (`android:label`), título da janela e recursos do `.exe` no Windows, instalador (AppName, atalhos, desinstalação), PWA (manifest e `index.html`), título da release no GitHub, cabeçalhos e textos do app que dizem "Calculadora DARF" (casca, Conta, login web, falha inicial, aviso de outra aba, página de login concluído, convite de compartilhamento, nome do app nas notificações do Windows).
- A aba **Radar** passa a se chamar **Meu radar** (os botões "+  Meu radar" e "Meu radar" do gráfico já combinam com esse nome e ficam como estão).
- Ícone novo em todas as plataformas: Android (legado + adaptativo com camadas `fundo`/`frente` + monocromático do Android 13), Windows (`app_icon.ico` e ícone do instalador), web (ícones da PWA e favicon) e o ícone pequeno das notificações Android (silhueta do radar).

## O que NÃO muda (dados e atualização)
Identificadores que, se mudassem, perderiam dados ou quebrariam a atualização por cima:
- `applicationId` Android, repositório `JoaoGabrielOT/CalculadoraDARF`, nomes dos assets da release (`CalculadoraDARF.exe`, `CalculadoraDARF.apk`), manifesto do atualizador.
- Windows: `ProductName` e `CompanyName` do `Runner.rc` (o path_provider monta a pasta de dados com eles; o nome novo vai só no `FileDescription`), `AppId` do Inno, pasta de instalação (`Programs\Calculadora DARF`), nome do executável (`calculadoradarf.exe`), pasta de dados `%APPDATA%\JoaoGabrielOT\Calculadora DARF`, AUMID `JoaoGabrielOT.CalculadoraDARF`.
- Google: nome da planilha (`nomePlanilha = 'Calculadora DARF'`, é como o app acha a planilha existente) e a pasta "Calculadora DARF - Relatórios" (alimentada pela automação externa).
- User-Agent das requisições.
- Versão Python legada (`android/main.py`, `calculadora_darf.py`).

## Decisões de implementação
- Atalhos antigos do Windows ("Calculadora DARF.lnk" no menu Iniciar e na área de trabalho) são apagados pelo instalador novo (`[InstallDelete]`), para não ficarem dois atalhos.
- Ícones gerados por `app/tool/gerar_icones.dart` a partir de PNGs-fonte em `assets/` (raiz), como hoje; os PNGs-fonte são renderizados dos SVGs de `docs/marca/`. O ICO usa a versão de 16 px nos tamanhos 16 e 24.
- Versão 2.15.0.

## Abordagens consideradas
1. Trocar só o que o usuário vê, preservando identificadores internos (escolhida): sem migração de dados, atualização por cima continua funcionando.
2. Renomear tudo (pacote, pastas, assets, planilha): exigiria migração de dados e reinstalação no Android. Descartada.
