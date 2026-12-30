"""Optional source for the B07 print sheet. From repo root:
py -3.14 -m pip install Pillow==12.3.0
py -3.14 Tools/game/Typeset-ParcelStation.py
"""
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2] / "Build/floor-protocol/assets"
BLUE, DEEP, SKY = "#0664cb", "#073d88", "#0092ef"
SUN, WHITE, INK = "#ffcf36", "#fffdf3", "#18283a"
sheet = Image.new("RGB", (2048, 1024), BLUE)
draw = ImageDraw.Draw(sheet)
rng = Random(701)


def rect(x, y, w, h, color):
    draw.rectangle((x, y, x + w - 1, y + h - 1), color)


def line(x, y, text, size, color=WHITE, stroke=0, tracking=0):
    font = ImageFont.truetype(str(ROOT / "fonts/NotoSansCJKsc-Regular.otf"), size)
    for c in text:
        draw.text((x, y), c, color, font=font, anchor="lm", stroke_width=stroke)
        x += draw.textlength(c, font=font) + tracking


def swift(x, y, s):
    # A folded waybill becomes a swallow, carrying a little yellow carton.
    def fold(color, *points):
        draw.polygon([(round(x + a*s), round(y + b*s)) for a, b in points], color)
    fold(WHITE, (0, 6), (101, 28), (123, 68), (158, 38), (197, 38),
         (218, 54), (188, 54), (147, 101), (104, 101))
    fold("#88dcff", (4, 68), (54, 68), (97, 104), (34, 104), (73, 93))
    fold("#0d50ab", (37, 23), (108, 58), (121, 85))
    fold(SUN, (173, 82), (195, 92), (195, 121), (173, 111))
    fold("#ffad17", (199, 92), (221, 82), (221, 111), (199, 121))
    fold("#ffe995", (175, 78), (197, 68), (219, 78), (197, 88))


# Long face, matching blade returns and the suspended counter board.
for y in range(240):
    rect(0, y, 2048, 1, (5, 105 - y//14, 213 - y//11))
draw.polygon([(1640, 240), (1930, 0), (2048, 0), (2048, 240)], "#0873db")
draw.polygon([(1840, 240), (2048, 25), (2048, 240)], SKY)
swift(135, 42, 1.25)
line(479, 108, "槐荫驿站", 170, stroke=4, tracking=27)
rect(1316, 54, 3, 126, "#88c9ff")
line(1402, 76, "快递收发", 62, stroke=3, tracking=18)
line(1404, 159, "槐荫里社区店", 38, stroke=1, tracking=15)
rect(0, 240, 2048, 16, DEEP)
rect(0, 256, 512, 192, BLUE)
swift(38, 287, .98)
line(282, 345, "快递", 86, stroke=3, tracking=3)
rect(512, 256, 640, 192, BLUE)
line(580, 342, "请出示取件码", 71, stroke=2, tracking=15)
rect(550, 396, 85, 7, SUN)
rect(1152, 256, 896, 192, WHITE)
line(1202, 343, "卸货区", 95, DEEP, 3, 8)
rect(1570, 295, 3, 110, BLUE)
line(1636, 344, "请勿停车", 72, INK, 3, 8)

# One shelf end, five shelf tickets, and two runs of safety vinyl.
for i, code in enumerate(["01", "02", "03", "04"]):
    x = i*256
    rect(x, 448, 256, 144, BLUE)
    line(x+27, 512, code, 111, WHITE, 3)
    line(x+180, 515, "区", 45, WHITE, 2)
    rect(x+26, 571, 199, 5, SUN)
for i in range(5):
    x = 1024 + i*200
    rect(x, 448, 200, 144, SUN)
    line(x+32, 511, str(i+1), 106, INK, 4)
    line(x+111, 521, "层", 48, INK, 2)
for i, text in enumerate(["快递代收", "寄件服务"]):
    x = i*1024
    rect(x, 592, 1024, 96, BLUE)
    for k in [0, 512]:
        swift(x+k+37, 604, .55)
        line(x+k+188, 636, text, 48, stroke=2, tracking=23)

# The door notice, crate stencils and eight different thermal labels.
rect(0, 688, 288, 336, WHITE)
rect(0, 688, 288, 78, BLUE)
line(39, 724, "取件须知", 42, WHITE, 2, 15)
for i, text in enumerate(["出示取件码", "核对收件人", "扫码后取走"]):
    y = 807 + i*67
    rect(22, y-18, 37, 37, BLUE)
    line(32, y-2, str(i+1), 26, WHITE, 1)
    line(78, y-2, text, 30, INK, 1, 6)
rect(24, 987, 239, 6, SUN)
for i, text in enumerate(["纸箱回收", "待发件", "易碎 轻放"]):
    x = 288
    y = 688 + i*112
    rect(x, y, 352, 112, [BLUE, DEEP, "#be341e"][i])
    line(x+[47, 76, 44][i], y+51, text, 54, WHITE, 2, 12)
for i in range(8):
    x = 640 + (i%4 if i<4 else i%2)*352
    y = 688 if i<4 else 800 + (i-4)//2*112
    rect(x, y, 352, 112, WHITE)
    cursor = x+15
    while cursor < x+184:
        w = rng.randrange(1, 6)
        rect(cursor, y+12, w, 44, INK)
        cursor += w + rng.randrange(2, 6)
    for j in range(3):
        rect(x+15, y+65+j*11, rng.randrange(79, 170), 5, INK)
    rect(x+204, y+10, 3, 92, INK)
    line(x+219, y+28, "槐荫里", 20, INK, 1, 5)
    line(x+217, y+69, str(213+i*47), 50, INK, 2)

# Red loop-pile mat.
rect(1344, 800, 704, 224, "#972a20")
for y in range(802, 1024, 3):
    rect(1344, y, 704, 1, "#82211b")
for inset in (9, 14):
    draw.rectangle((1344+inset, 800+inset, 2047-inset, 1023-inset), outline="#e8b666", width=2)
line(1462, 904, "欢迎光临", 94, "#f2cc80", 3, 31)
for _ in range(4600):
    draw.point((rng.randrange(1344, 2048), rng.randrange(800, 1024)), "#78261c")
sheet.save(ROOT / "fieldwork/parcel_depot.png")
