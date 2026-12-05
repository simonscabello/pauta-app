"""Desenha a marca Pauta (a mínima caligráfica) e escreve os assets de cada plataforma.

Execute da raiz de pauta-app/:

    python3 tools/generate_brand_assets.py
    dart run flutter_launcher_icons

O segundo comando gera os recursos Android do ícone a partir das fontes em
assets/branding. Os ícones da Web e a abertura do Android são escritos aqui:
o pacote usa a mesma imagem para ícone normal e maskable, que precisam de
bordas diferentes, e não sabe da abertura.

**A marca é esta geometria**, e não um arquivo de design: uma mínima de
cabeça inclinada com um furo mais inclinado que ela (a borda engrossa dos
lados e afina em cima e embaixo, como a nota impressa) e a haste para baixo,
o que faz dela o p de "pauta". Tudo sai daqui — PNGs, o SVG do site e do
admin, e o desenho que o boot da Web anima (`web/index.html` copia o
`svg_paths()` abaixo). Mudou a forma, rode de novo e copie o SVG.

Escreve:

    assets/branding/pauta_glyph.png          a nota branca no quadrado de 100
                                             unidades, sem recentrar — o app
                                             tinge (`AppBrandGlyph`) e alinha
                                             ao texto pelas medidas do quadrado
    assets/branding/pauta_adaptive_foreground.png   nota branca na safe zone
    assets/branding/pauta_icon.png           ícone completo, Android antigo
    assets/branding/pauta_symbol.svg         a nota em currentColor
    assets/branding/pauta_favicon.svg        ícone pequeno: cobalto e nota branca
    android/.../drawable-*/splash_symbol.png a nota lima da abertura do Android
    android/.../drawable-*/ic_stat_pauta.png a nota branca dos avisos (barra de status)
    web/icons/*, web/favicon.png             (badge-96.png: a nota branca do aviso da Web)
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
BRANDING = ROOT / "assets/branding"
RES = ROOT / "android/app/src/main/res"

# A paleta (AppColors): o cobalto é o chão do ícone e da abertura, a lima é a
# nota da abertura e o branco é a nota do ícone.
COBALT = (0x24, 0x48, 0xD8)
LIME = (0xCB, 0xEF, 0x5B)
WHITE = (0xFF, 0xFF, 0xFF)

# --- A geometria, num quadrado de 100 unidades ---
HEAD = (50.0, 34.0)
OUTER = (26.5, 20.0, -20.0)  # semieixos e inclinação da cabeça, em graus
HOLE = (15.0, 7.0, -38.0)  # o furo, mais estreito e mais inclinado
STEM_X = 29.2
STEM_Y = (38.0, 83.0)
STEM_W = 10.0

# A haste engrossa no ícone pequeno: a 13 px a de 10 unidades vira um fio de
# 1,3 px e a nota perde a perna. Pares (lado da nota em px, largura da haste).
STEM_BY_SIZE = ((13, 15.0), (18, 13.0), (24, 11.0), (48, 10.0))

# Quanto do raio a nota pode ocupar, do centro da caixa até o ponto mais
# distante do desenho. O Android recorta o adaptativo num círculo de 72dp em
# 108 e garante os 66dp de dentro (raio 30,6%); a abertura do Android 12+
# garante um círculo de 192dp em 288 (33,3%). O maskable da Web garante 40%.
RAIO_ADAPTIVE = 0.29
RAIO_SPLASH = 0.29
RAIO_MASKABLE = 0.36
RAIO_ICONE = 0.33
RAIO_STATUS = 0.46  # a barra de status: 22dp úteis em 24

SS = 4  # superamostragem: desenha a 4x e reduz, para a borda sair lisa


def stem_width(glyph_px: float) -> float:
    pts = STEM_BY_SIZE
    if glyph_px <= pts[0][0]:
        return pts[0][1]
    for (a, wa), (b, wb) in zip(pts, pts[1:]):
        if glyph_px <= b:
            return wa + (wb - wa) * (glyph_px - a) / (b - a)
    return STEM_W


def _ellipse(cx, cy, rx, ry, deg, n=360):
    t = math.radians(deg)
    c, s = math.cos(t), math.sin(t)
    return [
        (cx + rx * math.cos(a) * c - ry * math.sin(a) * s,
         cy + rx * math.cos(a) * s + ry * math.sin(a) * c)
        for a in (2 * math.pi * i / n for i in range(n))
    ]


def glyph_mask(px: int, stem: float = STEM_W) -> Image.Image:
    """A nota no quadrado de 100 unidades, em `px` de lado, como máscara L."""
    big = px * SS
    k = big / 100
    im = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(im)
    pt = lambda p: (p[0] * k, p[1] * k)
    d.polygon([pt(p) for p in _ellipse(*HEAD, *OUTER)], fill=255)
    d.polygon([pt(p) for p in _ellipse(*HEAD, *HOLE)], fill=0)
    r = stem / 2
    d.rounded_rectangle(
        ((STEM_X - r) * k, (STEM_Y[0] - r) * k, (STEM_X + r) * k, (STEM_Y[1] + r) * k),
        radius=r * k,
        fill=255,
    )
    return im.resize((px, px), Image.Resampling.LANCZOS)


def _bbox_e_raio(mask: Image.Image):
    """Centro da caixa do desenho e o raio até o pixel mais distante dele."""
    x0, y0, x1, y1 = mask.point(lambda v: 255 if v > 40 else 0).getbbox()
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    px = mask.load()
    w, h = mask.size
    r2 = max(
        (x - cx) ** 2 + (y - cy) ** 2
        for y in range(0, h, 2) for x in range(0, w, 2) if px[x, y] > 40
    )
    return cx, cy, math.sqrt(r2)


# Medido uma vez, no quadrado de 100: onde fica o centro do desenho e quanto
# ele ocupa. A abertura do Flutter usa os mesmos números para começar a nota
# exatamente onde o sistema a deixou (ver `SplashGlyphGeometry`).
_M = glyph_mask(1000)
GLYPH_CX, GLYPH_CY, GLYPH_R = (v / 10 for v in _bbox_e_raio(_M))


def nota_centrada(lado: int, raio: float, cor, stem: float | None = None) -> Image.Image:
    """A nota recentrada pela caixa do desenho e com raio = `raio` do lado."""
    escala = raio * lado / GLYPH_R  # px por unidade
    box = round(100 * escala)
    g = glyph_mask(box, stem if stem is not None else stem_width(box * 0.55))
    ox = round(lado / 2 - GLYPH_CX * escala)
    oy = round(lado / 2 - GLYPH_CY * escala)
    tela = Image.new("RGBA", (lado, lado), cor + (0,))
    tela.paste(Image.new("RGBA", (box, box), cor + (255,)), (ox, oy), g)
    return tela


def icone(lado: int, raio_nota: float, canto: float | None) -> Image.Image:
    """Cobalto com a nota branca. `canto` em fração do lado; None sangra."""
    big = lado * SS
    fundo = Image.new("RGBA", (big, big), COBALT + (0,))
    forma = Image.new("L", (big, big), 0)
    ImageDraw.Draw(forma).rounded_rectangle(
        (0, 0, big - 1, big - 1), radius=(canto or 0) * big, fill=255
    )
    fundo.paste(Image.new("RGBA", (big, big), COBALT + (255,)), (0, 0), forma)
    fundo = fundo.resize((lado, lado), Image.Resampling.LANCZOS)
    fundo.alpha_composite(nota_centrada(lado, raio_nota, WHITE))
    return fundo


def svg_paths(stem: float = STEM_W) -> str:
    """O mesmo desenho em SVG: cabeça e furo por arcos, haste por traço."""
    def arco(cx, cy, rx, ry, deg):
        t = math.radians(deg)
        ax, ay = cx + rx * math.cos(t), cy + rx * math.sin(t)
        bx, by = 2 * cx - ax, 2 * cy - ay
        f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")
        return (f"M{f(ax)} {f(ay)}A{f(rx)} {f(ry)} {f(deg)} 1 1 {f(bx)} {f(by)}"
                f"A{f(rx)} {f(ry)} {f(deg)} 1 1 {f(ax)} {f(ay)}Z")
    head = arco(*HEAD, *OUTER) + arco(*HEAD, *HOLE)
    return (
        f'<path fill="currentColor" fill-rule="evenodd" d="{head}"/>'
        f'<path d="M{STEM_X} {STEM_Y[0]:g}V{STEM_Y[1]:g}" fill="none" '
        f'stroke="currentColor" stroke-width="{stem:g}" stroke-linecap="round"/>'
    )


def salvar(imagem: Image.Image, caminho: Path) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(caminho, optimize=True)
    print(f"{caminho.relative_to(ROOT)}  {imagem.size[0]}x{imagem.size[1]}")


def escrever(texto: str, caminho: Path) -> None:
    caminho.write_text(texto, encoding="utf-8")
    print(caminho.relative_to(ROOT))


def main() -> None:
    # Dentro do app: a nota branca, tingida na hora pelo `AppBrandGlyph`.
    # 768 px cobre a abertura (a nota chega a ~150dp em tela 3x).
    branca = Image.new("RGBA", (768, 768), WHITE + (0,))
    branca.paste(Image.new("RGBA", (768, 768), WHITE + (255,)), (0, 0), glyph_mask(768))
    salvar(branca, BRANDING / "pauta_glyph.png")

    salvar(nota_centrada(1024, RAIO_ADAPTIVE, WHITE), BRANDING / "pauta_adaptive_foreground.png")
    salvar(icone(1024, RAIO_ICONE, 0.22), BRANDING / "pauta_icon.png")

    # A abertura do Android: 288dp de caixa, a mesma no 11 (bitmap no centro,
    # no tamanho próprio) e no 12+ (o sistema escala para 288dp).
    for pasta, fator in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        salvar(nota_centrada(round(288 * fator), RAIO_SPLASH, LIME, STEM_W),
               RES / f"drawable-{pasta}/splash_symbol.png")

    # O ícone da barra de status: o Android pinta só o alfa, de branco. Com o
    # ícone do app no lugar ele virava um quadrado branco. 24dp com 1dp de
    # folga; a haste é a do favicon, porque a nota fica com uns 15dp.
    for pasta, fator in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        salvar(nota_centrada(round(24 * fator), RAIO_STATUS, WHITE, 14.0),
               RES / f"drawable-{pasta}/ic_stat_pauta.png")
    # O mesmo para o aviso da Web: o Chrome do Android usa o `badge` como
    # máscara na barra de status, e com o ícone colorido dava o quadrado.
    salvar(nota_centrada(96, RAIO_STATUS, WHITE, 14.0), ROOT / "web/icons/badge-96.png")

    for lado in (192, 512):
        salvar(icone(lado, RAIO_ICONE, 0.22), ROOT / f"web/icons/Icon-{lado}.png")
        salvar(icone(lado, RAIO_MASKABLE, None), ROOT / f"web/icons/Icon-maskable-{lado}.png")
    # O iPhone arredonda o ícone sozinho e pinta de preto o que for
    # transparente: o da tela de início sangra até a borda.
    salvar(icone(180, RAIO_MASKABLE, None), ROOT / "web/icons/Icon-apple-180.png")
    salvar(icone(64, 0.40, 0.22), ROOT / "web/favicon.png")

    escrever(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
        f"{svg_paths()}</svg>\n",
        BRANDING / "pauta_symbol.svg",
    )
    escrever(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
        '<rect width="100" height="100" rx="22" fill="#2448D8"/>'
        f'<g color="#FFFFFF" transform="translate({50 - GLYPH_CX * 0.8:.2f} {50 - GLYPH_CY * 0.8:.2f}) scale(0.8)">'
        f"{svg_paths(14)}</g></svg>\n",
        BRANDING / "pauta_favicon.svg",
    )
    print(f"centro da nota ({GLYPH_CX:.2f}, {GLYPH_CY:.2f}), raio {GLYPH_R:.2f} no quadrado de 100")


if __name__ == "__main__":
    main()
