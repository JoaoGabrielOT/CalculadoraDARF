"""Renderiza os PNGs-fonte do ícone a partir de docs/marca/*.svg com o Chrome headless.
Rodar na raiz do repositório: python app/tool/renderizar_marca.py
Depois: (cd app && dart run tool/gerar_icones.dart)
Gera em assets/: logo.png (1024), icone_janela.png (256), icone_pequeno.png (1024, variante -16),
icone_frente.png, icone_fundo.png, icone_mono.png (1024)."""
import os, subprocess, tempfile, base64, shutil

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MARCA = os.path.join(RAIZ, 'docs', 'marca')
ASSETS = os.path.join(RAIZ, 'assets')
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'


def renderizar(svg, saida, lado, arredondar=False, esconder=None):
    uri = 'data:image/svg+xml;base64,' + base64.b64encode(open(svg, 'rb').read()).decode()
    css = 'html,body{margin:0;background:transparent}'
    if arredondar:
        css += 'img{border-radius:22%}'
    texto = open(svg, encoding='utf-8').read()
    if esconder:
        # esconder uma camada: remove o grupo do SVG embutido via CSS dentro do próprio SVG
        texto = texto.replace('<svg ', '<svg ', 1).replace(
            '</svg>', f'<style>#{esconder}{{display:none}}</style></svg>')
        uri = 'data:image/svg+xml;base64,' + base64.b64encode(texto.encode('utf-8')).decode()
    pagina = f'<!doctype html><meta charset="utf-8"><style>{css}</style><img src="{uri}" width="{lado}" height="{lado}" style="display:block">'
    with tempfile.TemporaryDirectory() as d:
        h = os.path.join(d, 'p.html')
        open(h, 'w', encoding='utf-8').write(pagina)
        subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                        '--default-background-color=00000000', f'--screenshot={saida}',
                        f'--window-size={lado},{lado}', 'file:///' + h.replace(chr(92), '/')],
                       check=True, capture_output=True, timeout=120)


def main():
    cheio = os.path.join(MARCA, 'radar-b3.svg')
    peq = os.path.join(MARCA, 'radar-b3-16.svg')
    mono = os.path.join(MARCA, 'radar-b3-mono.svg')
    renderizar(cheio, os.path.join(ASSETS, 'logo.png'), 1024, arredondar=True)
    renderizar(cheio, os.path.join(ASSETS, 'icone_janela.png'), 256, arredondar=True)
    renderizar(peq, os.path.join(ASSETS, 'icone_pequeno.png'), 1024, arredondar=True)
    renderizar(cheio, os.path.join(ASSETS, 'icone_frente.png'), 1024, esconder='fundo')
    renderizar(cheio, os.path.join(ASSETS, 'icone_fundo.png'), 1024, esconder='frente')
    renderizar(mono, os.path.join(ASSETS, 'icone_mono.png'), 1024)


if __name__ == '__main__':
    main()
