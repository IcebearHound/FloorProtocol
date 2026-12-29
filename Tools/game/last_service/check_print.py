"""Silk screens for HY07's controlled crossing. Python 3.14.5 / Pillow 12.3.0.
Only the typesetter needs Pillow; Blender imports the cut list without it.
"""
from pathlib import Path
from functools import lru_cache

ROOT = Path(__file__).resolve().parents[3] / 'Build/floor-protocol/assets'
CUT = {
    'desk': (0, 0, 1480, 256), 'seal': (1480, 0, 568, 256),
    'audio': (0, 256, 1024, 224), 'guard': (1024, 256, 1024, 224),
    'enter': (0, 480, 1024, 176), 'leave': (1024, 480, 1024, 176),
    'hall': (0, 656, 1024, 176), 'lift': (1024, 656, 1024, 176),
    'A': (0, 832, 328, 492), 'B': (328, 832, 328, 492),
    'rules': (656, 832, 520, 492), 'staff': (1176, 832, 480, 492),
    'dial': (1656, 832, 392, 392), 'valve': (1656, 1224, 392, 100),
    'track': (0, 1324, 1024, 128), 'step': (1024, 1324, 1024, 128),
    'bar': (0, 1452, 784, 124), 'hatch': (784, 1452, 612, 124),
    'office': (1396, 1452, 652, 124),
    'form': (0, 1576, 688, 472), 'receipt': (688, 1576, 352, 472),
    'wait': (1040, 1576, 1008, 216), 'service': (1040, 1792, 1008, 256),
}
MILK, OCHRE, RUBY, BLUE, INK = '#f7f5ed', '#ffb438', '#b93024', '#143870', '#102241'


def uv(key):
    x, y, w, h = CUT[key]
    return ((x+5)/2048, (y+5)/2048, (x+w-5)/2048, (y+h-5)/2048)


def draw():
    from PIL import Image, ImageDraw, ImageFont
    from math import cos, sin

    sheet = Image.new('RGB', (2048, 2048), BLUE)

    @lru_cache(None)
    def font(px, condensed):
        path = ROOT / 'fonts' / ('Oswald-Variable.ttf' if condensed else 'NotoSansCJKsc-Regular.otf')
        f = ImageFont.truetype(str(path), px)
        if condensed:
            f.set_variation_by_axes([550])
        return f

    # Optical centering rather than alignment on the Latin cap height.
    def type_at(x, y, text, px, ink=INK, bold=0, condensed=False, spacing=0):
        face = font(px, condensed)
        line = list(text) if spacing else [text]
        left, top, right, base = face.getbbox(text)
        xx = x - (right+left+(len(line)-1)*spacing)/2
        for ch in line:
            pen.text((round(xx), round(y-(top+base)/2)), ch, font=face, fill=ink,
                     stroke_width=bold if condensed else round(bold*.6), stroke_fill=ink)
            xx += face.getlength(ch)+spacing

    def start(key, base):
        nonlocal pen
        x, y, w, h = CUT[key]
        ink = Image.new('RGB', (w, h), base)
        pen = ImageDraw.Draw(ink)
        return ink, (x, y)

    def arrow(x, y, length, ink, dx=0, dy=-1):
        shape = [(-.53,.005), (0,-.51), (.53,.005), (.39,.14), (.099,-.15),
                 (.099,.52), (-.099,.52), (-.099,-.15), (-.39,.14)]
        pen.polygon([(x+length*(-a*dy-b*dx), y+length*(a*dx-b*dy)) for a,b in shape], ink)

    def mark(x, y, r, ink):
        # Local shelter mark: stepped roof and a path cut out of two wings.
        for j in (-1, 1):
            for a in ([(0,-1), (1,-.4), (1,-.16), (0,-.75)],
                      [(0,-.6), (.94,-.04), (.94,.42), (.59,.65), (.59,.016), (0,-.32)],
                      [(.42,.035), (.42,.73), (.04,.955), (.23,-.078)]):
                pen.polygon([(x+j*u*r, y+v*r) for u,v in a], ink)

    pen = None
    card, p = start('desk', MILK)
    pen.rectangle((0,0,290,256), BLUE)
    type_at(142,129,'07',230,MILK,1,True)
    type_at(808,105,'来访核验',151,BLUE,6,spacing=61)
    type_at(807,216,'VISITOR REGISTRATION',33,BLUE,0,True,13)
    pen.line((1305,32,1305,225),BLUE,4)
    mark(1390,128,62,RUBY)
    sheet.paste(card,p)

    card,p = start('seal',BLUE)
    mark(95,128,72,MILK)
    type_at(363,86,'槐荫片区',61,MILK,2,spacing=12)
    pen.line((206,142,514,142),MILK,3)
    type_at(362,177,'HY   /   SAFE  07',31,MILK,0,True,6)
    sheet.paste(card,p)

    for key,title,sub in [('audio','问询录音','AUDIO RECORDS'),('guard','安保室','SECURITY')]:
        card,p = start(key,BLUE)
        type_at(608,84,title,118,MILK,5,spacing=35)
        type_at(608,183,sub,28,MILK,0,True,10)
        pen.line((228,28,228,196),MILK,3)
        if key=='guard':
            arrow(116,112,126,OCHRE)
        else:
            pen.rounded_rectangle((79,37,152,130),34,fill=MILK)
            pen.arc((56,46,175,154),0,180,MILK,12)
            pen.line((115,149,115,180),MILK,13)
            pen.line((78,180,153,180),MILK,11)
            for y in (65,83,101):
                pen.line((103,y,128,y),BLUE,6)
        sheet.paste(card,p)

    for key, title, sub, letter in [('enter','气闸通道','AIRLOCK', 'A'),('leave','气闸通道','AIRLOCK','B'),
                                     ('hall','观察厅','OBSERVATION','B'),('lift','电梯前厅','ELEVATORS','A')]:
        card,p = start(key,INK)
        pen.rectangle((0,0,178,176),OCHRE)
        type_at(91,89,letter,156,INK,2,True)
        type_at(534,70,title,98,MILK,4,spacing=30)
        type_at(535,145,sub,24,MILK,0,True,8)
        arrow(930,88,96,MILK)
        sheet.paste(card,p)

    for key,title in [('A','外闸'),('B','内闸')]:
        card,p = start(key,BLUE)
        type_at(164,182,key,360,MILK,0,True)
        pen.line((43,356,285,356),OCHRE,9)
        type_at(166,420,title,73,MILK,3,spacing=30)
        sheet.paste(card,p)

    card,p = start('rules', MILK)
    pen.rectangle((0,0,520,110),RUBY)
    type_at(260,55,'双门互锁',68,MILK,3,spacing=19)
    for i,line in enumerate(['黄线外候检','进入后向前走','均压后自动开门']):
        y=182+101*i
        pen.ellipse((28,y-27,82,y+27),BLUE)
        type_at(55,y,str(i+1),34,MILK,0,True)
        type_at(105+len(line)*27,y,line,50,INK,2,spacing=4)
        pen.line((32,y+52,488,y+52),INK,2)
    sheet.paste(card,p)

    card,p = start('staff',BLUE)
    mark(240,126,91,MILK)
    type_at(240,290,'内勤专用',81,MILK,3,spacing=11)
    pen.line((43,360,437,360),OCHRE,6)
    type_at(240,414,'STAFF ONLY',33,MILK,0,True,10)
    sheet.paste(card,p)

    card,p = start('dial',MILK)
    for i in range(41):
        a=-2.35+i*4.7/40
        def tick(r):
            return (196+r*sin(a),196-r*cos(a))
        pen.line([tick(181),tick(149 if i%5==0 else 162)],RUBY if i>34 else INK,6 if i%5==0 else 3)
        if not i%10:
            type_at(*tick(118),str(i*2-40),25,INK,0,True)
    type_at(196,265,'压差',25,INK,1,spacing=5)
    type_at(196,310,'Pa',23,INK,0,True)
    sheet.paste(card,p)

    for key,title,base,fg,sz in [
            ('valve','均 压 阀',INK,MILK,57), ('track','门 区 勿 停 留',OCHRE,INK,72),
            ('step','请 在 黄 线 外 等 候',INK,OCHRE,68), ('bar','自 动 门    保 持 距 离',BLUE,MILK,61),
            ('hatch','证 件 传 递 槽',INK,MILK,64), ('office','核 验 值 班 室',BLUE,MILK,64)]:
        card,p = start(key,base)
        w,h=card.size
        type_at(w*.5,h*.5,title,sz,fg,3,spacing=7)
        if key in ('step','track'):
            for s in [1,-1]:
                for i in range(4):
                    x=w*.5+s*(w*.5-i*38-31)
                    pen.polygon([(x+s*a,b) for a,b in [(-21,96),(-3,96),(23,32),(5,32)]],fg)
        sheet.paste(card,p)

    card,p = start('form','#f5f1dd')
    type_at(321,57,'夜间来访核验登记表',45,INK,2,spacing=7)
    pen.rectangle((27,107,658,434),outline=INK,width=3)
    for y in (175,242,309,376):
        pen.line((27,y,658,y),INK,2)
    pen.line((168,108,168,434),INK,2)
    for i,line in enumerate(['时 段','事 由','证 号','复 核','留 存']):
        type_at(96,141+i*66,line,26)
    type_at(332,140,'22:00  —  06:00',30,INK,0,True,3)
    for i in range(12):
        pen.rectangle((197+i*30,257,220+i*30,292),outline=INK,width=2)
    pen.ellipse((469,257,647,435),outline=RUBY,width=6)
    pen.ellipse((479,267,637,425),outline=RUBY,width=2)
    mark(558,324,39,RUBY)
    type_at(558,387,'核验专用',24,RUBY,1,spacing=2)
    sheet.paste(card,p)

    card,p = start('receipt',MILK)
    pen.rectangle((0,0,352,82),BLUE)
    type_at(176,41,'来访回执',45,MILK,1,spacing=9)
    type_at(177,188,'07',149,BLUE,1,True)
    for y in (276,294,370,449):
        pen.line((28,y,324,y),BLUE,2)
    type_at(176,331,'请 妥 善 保 管',31,INK,1)
    for x in range(34,320,7):
        pen.line((x,388,x,430),INK,2 if x%3 else 5)
    sheet.paste(card,p)

    for key,caption,sub in [('wait','候 检 区','WAITING AREA'),('service','登 记 处','REGISTRATION')]:
        card,p = start(key,BLUE)
        w,h=card.size
        type_at(540,h*.38,caption,110,MILK,5,spacing=12)
        type_at(540,h*.81,sub,31,MILK,0,True,9)
        arrow(132,h/2,113,OCHRE,-1 if key=='wait' else 1,0)
        sheet.paste(card,p)
    sheet.save(ROOT/'last_service/check_print.png', compress_level=9)


if __name__ == '__main__':
    draw()
