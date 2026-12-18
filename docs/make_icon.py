"""Icône KeyLink : un clavier alu vu de face, rangée du haut allumée, sur fond vert.
Même squircle, mêmes dégradés, mêmes ombres et même alu que l'icône d'iMacLink (make_icon.py).

    python3 docs/make_icon.py docs/AppIcon.png              # 1024 px
    python3 docs/make_icon.py --icns Resources/AppIcon.icns # toutes les tailles, pour macOS
"""
import cairocffi as cairo, io, math, struct, sys

def hexc(s, a=1.0):
    s = s.lstrip('#'); return (int(s[0:2], 16) / 255, int(s[2:4], 16) / 255, int(s[4:6], 16) / 255, a)

def squircle(ctx, x, y, w, h, n=5.0, steps=400):
    cx, cy, a, b = x + w / 2, y + h / 2, w / 2, h / 2
    for i in range(steps + 1):
        t = 2 * math.pi * i / steps
        ct, st = math.cos(t), math.sin(t)
        px = cx + a * math.copysign(abs(ct) ** (2 / n), ct)
        py = cy + b * math.copysign(abs(st) ** (2 / n), st)
        (ctx.move_to if i == 0 else ctx.line_to)(px, py)
    ctx.close_path()

def rrect(ctx, x0, y0, x1, y1, r):
    r = min(r, (x1 - x0) / 2, (y1 - y0) / 2)
    ctx.new_sub_path()
    ctx.arc(x1 - r, y0 + r, r, -math.pi / 2, 0)
    ctx.arc(x1 - r, y1 - r, r, 0, math.pi / 2)
    ctx.arc(x0 + r, y1 - r, r, math.pi / 2, math.pi)
    ctx.arc(x0 + r, y0 + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()

def lin(x0, y0, x1, y1, stops):
    g = cairo.LinearGradient(x0, y0, x1, y1)
    for off, col in stops:
        g.add_color_stop_rgba(off, *(hexc(col) if isinstance(col, str) else col))
    return g

SHADOW = (0.01, 0.20, 0.11)

def background(ctx):
    ctx.rectangle(0, 0, 1024, 1024)
    ctx.set_source(lin(150, 120, 880, 920, [(0, '#6FE39A'), (0.55, '#2DBE72'), (1, '#0A8F5C')])); ctx.fill()
    hl = cairo.RadialGradient(300, 180, 20, 300, 180, 620)
    hl.add_color_stop_rgba(0, 1, 1, 1, 0.28); hl.add_color_stop_rgba(1, 1, 1, 1, 0)
    ctx.rectangle(0, 0, 1024, 1024); ctx.set_source(hl); ctx.fill()

# MARK: pictogrammes de la rangée du haut (dessinés dans un carré de côté 2, centré en 0,0)

def sun(ctx, big):
    r = 0.36 if big else 0.26
    ctx.arc(0, 0, r, 0, 2 * math.pi); ctx.fill()
    ctx.set_line_width(0.15); ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for i in range(8):
        a = i * math.pi / 4
        r0, r1 = r + 0.22, r + (0.42 if big else 0.24)
        ctx.move_to(r0 * math.cos(a), r0 * math.sin(a)); ctx.line_to(r1 * math.cos(a), r1 * math.sin(a)); ctx.stroke()

def play(ctx):
    for x in (0.28, 0.62):
        rrect(ctx, x, -0.46, x + 0.18, 0.46, 0.06); ctx.fill()
    ctx.move_to(-0.72, -0.48); ctx.line_to(0.08, 0); ctx.line_to(-0.72, 0.48); ctx.close_path(); ctx.fill()

def speaker(ctx, waves):
    ctx.save(); ctx.translate(-0.22 if waves else 0, 0)
    ctx.move_to(-0.62, -0.2); ctx.line_to(-0.34, -0.2); ctx.line_to(0.04, -0.52)
    ctx.line_to(0.04, 0.52); ctx.line_to(-0.34, 0.2); ctx.line_to(-0.62, 0.2); ctx.close_path(); ctx.fill()
    ctx.set_line_width(0.14); ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for k in range(waves):
        ctx.new_sub_path(); ctx.arc(0.08, 0, 0.32 + 0.27 * k, -0.85, 0.85); ctx.stroke()
    ctx.restore()

TOP = [lambda c: sun(c, False), lambda c: sun(c, True), play, lambda c: speaker(c, 1), lambda c: speaker(c, 3)]

def key(ctx, x0, y0, x1, y1, r, lit=False):
    rrect(ctx, x0 + 1, y0 + 6, x1 + 1, y1 + 6, r)
    ctx.set_source_rgba(*SHADOW, 0.26); ctx.fill()
    rrect(ctx, x0, y0, x1, y1, r)
    if lit:
        ctx.set_source(lin(x0, y0, x1, y1, [(0, '#4FD98A'), (1, '#0E9A62')])); ctx.fill_preserve()
        ctx.set_source_rgba(1, 1, 1, 0.35)
    else:
        ctx.set_source(lin(0, y0, 0, y1, [(0, '#FFFFFF'), (1, '#F4F6F8')])); ctx.fill_preserve()
        ctx.set_source_rgba(1, 1, 1, 0.9)
    ctx.set_line_width(1.5); ctx.stroke()

def keyboard(ctx):
    X0, X1, Y0, Y1 = 158, 866, 314, 722
    # Ombre au sol, puis tranche du boîtier
    for i in range(14):
        rrect(ctx, X0 + 6, Y0 + 14 + i * 2, X1 - 6, Y1 + 10 + i * 2, 46)
        ctx.set_source_rgba(*SHADOW, 0.028); ctx.fill()
    rrect(ctx, X0, Y0 + 10, X1, Y1 + 12, 44)
    ctx.set_source(lin(X0, 0, X1, 0, [(0, '#AEB5B9'), (0.5, '#D3D9DB'), (1, '#A6AEB2')])); ctx.fill()
    # Plateau alu
    rrect(ctx, X0, Y0, X1, Y1, 44)
    ctx.set_source(lin(0, Y0, 0, Y1, [(0, '#F4F6F8'), (0.6, '#E3E7EA'), (1, '#CFD5D9')])); ctx.fill_preserve()
    ctx.set_source_rgba(1, 1, 1, 0.75); ctx.set_line_width(2.5); ctx.stroke()
    pad, gap = 28, 13
    ix0, ix1, iy0, iy1 = X0 + pad, X1 - pad, Y0 + pad - 2, Y1 - pad
    # Rangée du haut : cinq touches allumées
    th = 88
    tw = (ix1 - ix0 - 4 * gap) / 5
    for i, glyph in enumerate(TOP):
        x = ix0 + i * (tw + gap)
        key(ctx, x, iy0, x + tw, iy0 + th, 17, lit=True)
        ctx.save(); ctx.translate(x + tw / 2, iy0 + th / 2); ctx.scale(37, 37)
        ctx.set_source_rgba(1, 1, 1, 1); glyph(ctx); ctx.restore()
    # Deux rangées de touches blanches décalées, puis la barre d'espace
    y = iy0 + th + gap
    h = (iy1 - y - 2 * gap) / 3
    layouts = [[1] * 9, [1.5] + [1] * 6 + [1.5], [1.15, 1.15, 4.4, 1.15, 1.15]]
    for row in layouts:
        unit = (ix1 - ix0 - gap * (len(row) - 1)) / sum(row)
        x = ix0
        for w in row:
            key(ctx, x, y, x + unit * w, y + h, 15); x += unit * w + gap
        y += h + gap

def draw(size):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    ctx = cairo.Context(surf)
    ctx.scale(size / 1024, size / 1024)
    for i in range(18):
        squircle(ctx, 100, 108 + i * 0.6, 824, 824)
        ctx.set_source_rgba(*SHADOW, 0.012); ctx.fill()
    ctx.save(); squircle(ctx, 100, 100, 824, 824); ctx.clip(); background(ctx); keyboard(ctx); ctx.restore()
    squircle(ctx, 100, 100, 824, 824)
    ctx.set_source_rgba(1, 1, 1, 0.22); ctx.set_line_width(3); ctx.stroke()
    return surf

def png(size):
    b = io.BytesIO(); draw(size).write_to_png(b); return b.getvalue()

def icns(path):
    kinds = [(b'icp4', 16), (b'icp5', 32), (b'ic07', 128), (b'ic08', 256), (b'ic09', 512),
             (b'ic10', 1024), (b'ic11', 32), (b'ic12', 64), (b'ic13', 256), (b'ic14', 512)]
    body = b''.join(k + struct.pack('>I', len(d) + 8) + d for k, d in ((k, png(s)) for k, s in kinds))
    open(path, 'wb').write(b'icns' + struct.pack('>I', len(body) + 8) + body)

if __name__ == '__main__':
    if sys.argv[1] == '--icns': icns(sys.argv[2])
    else: open(sys.argv[1], 'wb').write(png(1024))
