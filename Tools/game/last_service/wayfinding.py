"""Lettering for the three paper forms in carbon_roll.py.

The enamel faces in safe07/printing are finished artwork. Never overwrite
them when typesetting the separate survey and receipt documents.
"""
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont
from check_print import ROOT

BLUE, INK, PAPER, GOLD = '#133b79', '#112649', '#faf9f4', '#ffc04b'
WARD, STEEL, FILE, RUBY = '#185594', '#293343', '#743f2d', '#ad261d'


@lru_cache(180)
def face(size, numeral):
    f = ImageFont.truetype(str(ROOT / 'fonts' /
        ('Oswald-Variable.ttf' if numeral else 'NotoSansCJKsc-Regular.otf')), size)
    if numeral:
        f.set_variation_by_axes([550])
    return f


def line(d, s, x, y, w, h, ink, *, latin=False, tracking=False, weight=.026):
    # Keep wayfinding caps large, optically center on the visible glyphs.
    test = face(100, latin).getbbox(s)
    height = max(1, test[3] - test[1])
    size = int(min(w/(test[2]-test[0]+6), h/(height+6))*100)
    f = face(size, latin)
    glyphs = list(s) if tracking else [s]
    gap = min(size*.42, max(0, w-f.getlength(s))/max(1, len(glyphs)-1)) if tracking else 0
    l, t, r, b = f.getbbox(s)
    anchor = x - (l+r+gap*(len(glyphs)-1))*.5
    for g in glyphs:
        d.text((anchor, y-(t+b)*.5), g, font=f, fill=ink, stroke_width=round(size*weight))
        anchor += f.getlength(g)+gap
