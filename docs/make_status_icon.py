"""Icône de barre de menus (image modèle, noire) : un clavier, rangée du haut pleine.

    python3 docs/make_status_icon.py Resources/StatusIcon.png Resources/StatusIcon@2x.png
"""
import cairocffi as cairo, math, sys

def rrect(ctx, x0, y0, x1, y1, r):
    ctx.new_sub_path()
    ctx.arc(x1 - r, y0 + r, r, -math.pi/2, 0); ctx.arc(x1 - r, y1 - r, r, 0, math.pi/2)
    ctx.arc(x0 + r, y1 - r, r, math.pi/2, math.pi); ctx.arc(x0 + r, y0 + r, r, math.pi, 3*math.pi/2)
    ctx.close_path()

def draw(px, path):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    c = cairo.Context(s); c.scale(px / 36.0, px / 36.0)
    c.set_source_rgba(0, 0, 0, 1); c.set_line_width(2.5)
    rrect(c, 2.6, 8.2, 33.4, 28.2, 4); c.stroke()
    for i in range(4):                                   # rangée du haut
        rrect(c, 6.6 + i * 6.0, 12, 11.2 + i * 6.0, 15.4, 0.9); c.fill()
    for x in (6.6, 12.6, 18.6, 24.6):
        rrect(c, x, 17.3, x + 4.6, 19.7, 0.9); c.set_source_rgba(0, 0, 0, 0.6); c.fill()
    c.set_source_rgba(0, 0, 0, 0.6); rrect(c, 11.4, 21.8, 24.4, 24.2, 0.9); c.fill()
    s.write_to_png(path)

draw(18, sys.argv[1]); draw(36, sys.argv[2])
if len(sys.argv) > 3: draw(288, sys.argv[3])
