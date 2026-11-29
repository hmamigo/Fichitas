#!/usr/bin/env python3
"""Genera los SVG del icono de Fichitas (sin dependencias; solo la biblioteca estándar).

Uso: python3 tools/make_icon.py [carpeta_de_salida]   (por omisión: assets/icon/src)

Idea del dibujo: una pareja de fichas esmaltadas (filo dorado, cara de color, la misma
estrella en las dos = pareja) sobre un mosaico de cubos como el suelo del juego.
Salidas: full (icono completo, esquinas redondeadas), square (a sangre, para Play Store),
bg / fg / mono (capas del icono adaptable de Android). Los PNG los saca tools/render_icon.gd.
"""
import math, random, sys, os

PALETTE = ["#ffc629", "#42cd84", "#4a8ff5", "#ff7a6b", "#a98bff", "#ff9ac8", "#49c7d6", "#ffa63d"]
GOLD_TOP, GOLD_BOT, GOLD_EDGE = "#ffeaa6", "#d9a024", "#9c6208"
V = 512  # lado del lienzo


def star(cx, cy, R, r, rot=-90.0):
    pts = []
    for i in range(10):
        a = math.radians(rot + i * 36.0)
        rad = R if i % 2 == 0 else r
        pts.append("%.1f,%.1f" % (cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return "M" + " L".join(pts) + " Z"


def sparkle(cx, cy, s, fill, op=1.0):
    k = s * 0.22
    d = ("M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f Q%.1f,%.1f %.1f,%.1f Q%.1f,%.1f %.1f,%.1f Q%.1f,%.1f %.1f,%.1f Z" %
         (cx, cy - s, cx + k, cy - k, cx + s, cy, cx + k, cy + k, cx, cy + s,
          cx - k, cy + k, cx - s, cy, cx - k, cy - k, cx, cy - s))
    return '<path d="%s" fill="%s" fill-opacity="%.2f"/>' % (d, fill, op)


def defs():
    g = []
    g.append('<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d9eaff"/><stop offset="1" stop-color="#8fbaf2"/></linearGradient>')
    g.append('<radialGradient id="vig" cx="0.5" cy="0.45" r="0.75"><stop offset="0.55" stop-color="#2a63d4" stop-opacity="0"/><stop offset="1" stop-color="#2a63d4" stop-opacity="0.38"/></radialGradient>')
    g.append('<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (GOLD_TOP, GOLD_BOT))
    g.append('<linearGradient id="mint" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9af0c0"/><stop offset="1" stop-color="#2fb878"/></linearGradient>')
    g.append('<linearGradient id="blue" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7db3ff"/><stop offset="1" stop-color="#2a63d4"/></linearGradient>')
    g.append('<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.55"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient>')
    return "<defs>" + "".join(g) + "</defs>"


def cubes():
    """Mosaico de cubos vistos desde arriba, con borde inferior más oscuro (como el suelo del juego)."""
    rnd = random.Random(20261129)
    out = []
    n, cell = 8, V // 8
    for j in range(n):
        for i in range(n):
            col = rnd.choice(PALETTE)
            op = rnd.uniform(0.34, 0.55)
            x, y, s = i * cell + 5, j * cell + 5, cell - 10
            out.append('<rect x="%d" y="%d" width="%d" height="%d" rx="9" fill="%s" fill-opacity="%.2f"/>' % (x, y + 5, s, s, "#1d3f7a", op * 0.35))
            out.append('<rect x="%d" y="%d" width="%d" height="%d" rx="9" fill="%s" fill-opacity="%.2f"/>' % (x, y, s, s, col, op))
    return "".join(out)


def tile(cx, cy, rot, face, size=232, mono=False):
    h = size / 2.0
    star_d = star(0, 2, size * 0.30, size * 0.13)
    if mono:  # silueta: aro de la ficha con la cara vacía y la estrella llena
        outer = '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="58"/>' % (-h, -h, size, size)
        inner_pad = 26
        ring = ('<path fill-rule="evenodd" d="M%.1f,%.1f h%.1f a58,58 0 0 1 58,58 v%.1f a58,58 0 0 1 -58,58 h-%.1f a58,58 0 0 1 -58,-58 v-%.1f a58,58 0 0 1 58,-58 Z '
                'M%.1f,%.1f h%.1f a34,34 0 0 1 34,34 v%.1f a34,34 0 0 1 -34,34 h-%.1f a34,34 0 0 1 -34,-34 v-%.1f a34,34 0 0 1 34,-34 Z" fill="#000"/>' % (
                    -h + 58, -h, size - 116, size - 116, size - 116, size - 116,
                    -h + inner_pad + 34, -h + inner_pad, size - 2 * inner_pad - 68, size - 2 * inner_pad - 68,
                    size - 2 * inner_pad - 68, size - 2 * inner_pad - 68))
        return '<g transform="translate(%.1f %.1f) rotate(%.1f)">%s<path d="%s" fill="#000" stroke="#000" stroke-width="10" stroke-linejoin="round"/></g>' % (cx, cy, rot, ring, star_d)
    f = h - 28  # semilado de la cara
    p = []
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="58" fill="#10234a" fill-opacity="0.20"/>' % (-h + 4, -h + 20, size, size))   # sombra
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="58" fill="%s"/>' % (-h, -h + 11, size, size, GOLD_EDGE))                    # canto grueso
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="58" fill="url(#gold)"/>' % (-h, -h, size, size))                          # filo dorado
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="38" fill="#7a4a05" fill-opacity="0.55"/>' % (-f - 5, -f - 5, 2 * f + 10, 2 * f + 10))  # hueco
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="34" fill="url(#%s)"/>' % (-f, -f, 2 * f, 2 * f, face))                      # cara
    p.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="34" fill="url(#gloss)"/>' % (-f, -f, 2 * f, f * 0.95))                    # brillo
    p.append('<path d="%s" fill="#10234a" fill-opacity="0.22" transform="translate(0 7)" stroke="#10234a" stroke-opacity="0.22" stroke-width="12" stroke-linejoin="round"/>' % star_d)
    p.append('<path d="%s" fill="#fffdf2" stroke="#fffdf2" stroke-width="12" stroke-linejoin="round"/>' % star_d)                                 # estrella
    return '<g transform="translate(%.1f %.1f) rotate(%.1f)">%s</g>' % (cx, cy, rot, "".join(p))


def pair(mono=False):
    back = tile(188, 214, -9, "mint", mono=mono)
    front = tile(318, 298, 7, "blue", mono=mono)
    if mono:
        # En la silueta, la ficha de atrás deja un hueco alrededor de la de delante para que se lean las dos
        hole = ('<mask id="gap"><rect x="-100" y="-100" width="720" height="720" fill="#fff"/>'
                '<rect x="-136" y="-136" width="272" height="272" rx="74" fill="#000" transform="translate(318 298) rotate(7)"/></mask>')
        return hole + '<g mask="url(#gap)">' + back + "</g>" + front
    return back + front


def group(content, scale):
    # el par de fichas ocupa ~[84, 422] × [110, 406]; se centra en el lienzo y se escala
    return '<g transform="translate(256 256) scale(%.3f) translate(-253 -258)">%s</g>' % (scale, content)


def svg(body, size=V, clip=False):
    clip_def = '<clipPath id="r"><rect width="%d" height="%d" rx="112"/></clipPath>' % (V, V) if clip else ""
    open_g = '<g clip-path="url(#r)">' if clip else "<g>"
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s%s%s</g></svg>\n'
            % (size, size, V, V, defs().replace("</defs>", clip_def + "</defs>"), open_g, body))


def background():
    return '<rect width="%d" height="%d" fill="url(#sky)"/>%s<rect width="%d" height="%d" fill="url(#vig)"/>' % (V, V, cubes(), V, V)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join("assets", "icon", "src")
    os.makedirs(out, exist_ok=True)
    chispas = sparkle(414, 112, 34, "#ffd45e") + sparkle(92, 392, 22, "#fff4c2", 0.95) + sparkle(448, 214, 16, "#fff4c2", 0.9)
    files = {
        "icon_full.svg": svg(background() + group(pair(), 1.0) + chispas, clip=True),
        "icon_square.svg": svg(background() + group(pair(), 1.0) + chispas),
        "adaptive_background.svg": svg(background()),
        "adaptive_foreground.svg": svg(group(pair(), 0.74) + sparkle(372, 150, 24, "#ffd45e")),
        "adaptive_monochrome.svg": svg(group(pair(mono=True), 0.74)),
    }
    for name, text in files.items():
        with open(os.path.join(out, name), "w", encoding="utf-8") as f:
            f.write(text)
        print("escrito", os.path.join(out, name))


if __name__ == "__main__":
    main()
