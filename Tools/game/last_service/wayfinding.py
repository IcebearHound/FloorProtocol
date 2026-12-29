"""HY-07 / lettering schedule. Draw each plate on its own die.
The straight cuts and key order are a game contract, shared with both
directions of the door shaders and the two scales of the survey drawings.
Run with the same Python and Pillow as check_print.py. No source bitmaps.
"""
from functools import lru_cache
from math import sin, cos, tau
import json
import re
from PIL import Image, ImageDraw, ImageFont
from check_print import ROOT

OUT = ROOT / 'safe07/printing'
SRC = ROOT.parent / 'scripts/campaign'
BLUE, INK, PAPER, SILVER = '#133b79', '#112649', '#faf9f4', '#d3e1fb'
CHALK, DARK, GOLD, ICE = '#f8f8fa', '#0e1c34', '#ffc04b', '#75c8ff'
WARD, STEEL, FILE, RUBY = '#185594', '#293343', '#743f2d', '#ad261d'


def const(script, name):
    source = (SRC / ('safe07_' + script + '.gd')).read_text('utf8')
    at = source.index('const ' + name + '=') + len('const ' + name + '=')
    return json.JSONDecoder().raw_decode(source[at:].lstrip())[0]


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


def icon_for(title):
    for motif, words in [
            ('eye','观察 监控 安保 值守 留观 监管'), ('lift','梯'), ('power','配电 机组 充电 进线 母联 开关'),
            ('case','行李 货运 装卸 设备仓 物资 转运库 清点 备件 接收 出库'), ('cup','茶 咖啡 休息'),
            ('bed','病室 病床 寝室 隔离一 隔离二 一室 二室 病区'), ('medical','医 冷链 诊疗 护理 急救'),
            ('drop','泵 水 冷却 盥洗 洗涤 回流'), ('food','厨 配餐 餐桌 餐厅'), ('phone','机房 通信 内线'),
            ('key','门禁 凭证 身份 封存 复核'), ('file','档 卷 库 房 交收 存根 办公 人事 回执'),
            ('staff','员工 内勤 维修 更衣'), ('rail','担架 转运 通道 走廊 接驳 入口 出口 等候 候车')]:
        if any(a in title for a in words.split()):
            return motif
    return 'card'


def sign(d, kind, x, y, side, color, paper):
    """An original family of pictographs drawn on a 24-unit grid."""
    k = side/24
    def pt(u,v):
        return round(x+(u-12)*k), round(y+(v-12)*k)
    def rule(*p, width=2, tint=color):
        d.line([pt(*a) for a in p], fill=tint, width=max(2,round(k*width)), joint='curve')
    def poly(*p, tint=color):
        d.polygon([pt(*a) for a in p], fill=tint)
    def rect(a,b,c,e,r=1,tint=color):
        d.rounded_rectangle([pt(a,b),pt(c,e)], radius=round(r*k), fill=tint)
    def disc(u,v,r,tint=color):
        d.ellipse([pt(u-r,v-r),pt(u+r,v+r)], fill=tint)
    if kind in ('←','→','↑','↓'):
        p = [(2,10),(15,10),(9,4),(12,1),(23,12),(12,23),(9,20),(15,14),(2,14)]
        poly(*{'→':p,'←':[(24-a,b) for a,b in p],'↑':[(b,24-a) for a,b in p],'↓':[(b,a) for a,b in p]}[kind])
    elif kind=='eye':
        poly((0,12),(5,6),(10,4),(14,4),(19,6),(24,12),(19,18),(14,20),(10,20),(5,18))
        disc(12,12,6,paper); disc(12,12,3.8); disc(13.7,10.3,1.2,paper)
    elif kind=='lift':
        rect(2,8,22,23); rect(4,10,20,21,0,paper)
        rule((4,5),(8,1),(12,5)); rule((13,1),(17,5),(21,1))
        for i in [9,15]:
            disc(i,13,1.7); rect(i-1.7,15.3,i+1.7,21)
    elif kind=='power':
        poly((12,0),(19,0),(14,9),(21,9),(7,24),(10,14),(4,14))
    elif kind=='case':
        rect(7,2,17,10,2); rect(9,4,15,8,.3,paper); rect(1,7,23,21,2)
        for a in (6,17): rect(a,7,a+1.45,21,0,paper)
    elif kind=='cup':
        disc(18.5,13,5); disc(18.5,13,2.7,paper)
        rect(2,8,18,19,4); rect(2,8,18,12,.1); rect(1,21,22,22.7)
        for a in (7,13): rule((a-1,0),(a+1,3),(a,6),width=1.5)
    elif kind=='bed':
        rect(0,3,2.5,21); rect(1,14,24,17); rect(21.4,11,24,21); rect(10,8,23,15,2.4); disc(6.3,10.3,2.7)
    elif kind=='medical':
        rect(8,1,16,23,.3); rect(1,8,23,16,.3)
    elif kind=='drop':
        poly((12,0),(20,12),(4,12)); disc(12,14.9,8.5)
        rule((7,13),(7,16),(9,19),(12,20),width=1.5,tint=paper)
    elif kind=='food':
        rect(16,2,19,22); rect(13,2,19,14,3); rect(6,7,8,22)
        for a in (4,7,10): rect(a-.78,2,a+.78,9)
        rect(3.2,8,10.8,11,1.2)
    elif kind=='phone':
        poly((7,1),(4,2),(2,5),(3,10),(7,16),(13,21),(19,22),(23,19),(23,17),(16,14),(14,17),(10,14),(7,10),(10,8))
        rule((14,2),(18,3),(21,6),(22,10)); rule((13,7),(16,8),(17,11))
    elif kind=='key':
        disc(12,9,7.5); disc(12,9,4.8,paper); rect(2,9,22,23,2); disc(12,15,2.3,paper)
        rect(11,15,13,20,0,paper)
    elif kind=='file':
        rect(1,4,10,20,1.6); rect(1,7,23,21,1.6)
        rect(5,11,19,14,.6,paper); rect(7,12,17,13,.3)
    elif kind=='staff':
        disc(12,6,5.1); rect(2,13,22,22,4)
        poly((9,12),(15,12),(12,20),tint=paper)
    elif kind=='rail':
        rule((2,19),(22,19)); rule((3,15),(12,6),(21,15),width=3)
    elif kind=='queue':
        for i in (6,18):
            disc(i,5,3.4); rect(i-4,10,i+4,19,1.5); rect(i-2,15,i+2,23)
        rule((1,23),(23,1),width=5,tint=paper)
        rule((1,23),(23,1),width=2.1)
    else:
        rect(1,4,23,21,2); disc(7,10,3,paper); rect(3.2,14,10.8,18,1.5,paper)
        for a in [9,13,17]: rect(13,a-1,20,a+.5,.3,paper)


EN = ('LIFT LOBBY', 'STAFF ONLY', 'RECEPTION', 'SECURITY', 'STAFF ROOM', 'EQUIPMENT STORE',
      'OBSERVATION', 'RECORDS', 'IDENTITY CHECK', 'BACKUP POWER', 'COLD CHAIN', 'PERSONNEL',
      'ISOLATION', 'CLOSED STACKS', 'PUMP ROOM', 'VISITOR REGISTRATION')


def colors(title, motif):
    if '危险' in title or '低姿' in title or '仅限' in title:
        return RUBY, PAPER
    if motif in ('medical','bed') or '隔离' in title:
        return WARD, PAPER
    if motif in ('power','drop') or '机组' in title:
        return STEEL, GOLD
    if motif in ('file','cup','food'):
        return FILE, PAPER
    return BLUE, PAPER


def plate(size, title, which, i):
    w,h = size
    text = title.removeprefix('区/').replace('废弃办公区', '人事办公室')
    motif = icon_for(text)
    ground, ink = colors(text, motif)
    is_map = which.startswith('map_') or which=='annex' and i>=3
    if is_map:
        ground, ink = DARK, CHALK
    image = Image.new('RGB',size,ground)
    d = ImageDraw.Draw(image)
    if is_map:
        sign(d,motif,.133*w,.5*h,min(.176*w,.71*h),ICE,DARK)
        line(d,text,.601*w,.5*h,.706*w,h*.766,ink,tracking=True,weight=.019)
        return image
    if which=='zones':
        sign(d,motif,w*.135,h*.5,h*.755,ink,ground)
        d.line([(w*.265,h*.15),(w*.265,h*.85)],fill=ink,width=3)
        line(d,text,w*.633,h*.375,w*.66,h*.54,PAPER,tracking=True,weight=.016)
        level = 2 if i in (10,11,12) else 3 if i in (13,14) else 1
        line(d,f'B{level}   /   '+EN[i],w*.633,h*.798,w*.65,h*.216,ink,latin=True,weight=0)
        return image
    single = re.match(r'^(\d\d|A|B|DC|R|1|3)(?=[^\d])',text)
    leading = text[0] if text[0] in '↑←→' else ''
    if leading:
        text=text[1:]
    tail = text[-1] if text[-1] in '↑←→' else ''
    if tail:
        text=text[:-1]
    if single:
        text=text[single.end():]
    # Number first, then destination. An arrow consumes its own end bay.
    x0 = h*1.33
    x1 = w-h*(1.06 if tail else .18)
    if single:
        d.rectangle((0,0,x0*.86,h),fill=ink)
        line(d,single.group(),x0*.43,h*.49,h*.86,h*.79,ground,latin=True,weight=.008)
    else:
        sign(d,leading or motif,.58*h,h*.50,h*.73,ink,ground)
        d.rectangle((h*1.12,h*.123,h*1.12+3,h*.877),fill=ink)
    if tail:
        sign(d,tail,w-.574*h,h*.50,h*.74,ink,ground)
    if '/' in text:
        text=text.replace('/','  /  ')
    line(d,text,(x0+x1)*.5,h*.49,x1-x0,h*.718,PAPER,tracking=len(text)<7,weight=.018)
    return image


def marker():
    out=Image.new('RGB',(1254,1254),DARK)
    d=ImageDraw.Draw(out)
    for i,s in enumerate(('交接层','地下设施')):
        x=313+627*i
        for j in range(24):
            a=tau*j/24
            v=sin(a),-cos(a)
            r=146 if j%6==0 else 180
            d.line(((x+v[0]*r,255+v[1]*r),(x+v[0]*203,255+v[1]*203)),
                   fill=GOLD if j==0 else SILVER,width=16 if j%6==0 else 6)
        line(d,'N',x,103,117,83,GOLD,latin=True)
        sign(d,'↑',x,275,213,PAPER,DARK)
        line(d,s,x,537,554,103,PAPER,tracking=True,weight=.024)
    d.rounded_rectangle((48,669,579,1207),34,fill='#ffe4ae')
    sign(d,'key',313,816,210,INK,PAPER)
    line(d,'B-07',313,986,443,97,INK,latin=True)
    line(d,'寄存箱',313,1120,466,113,INK,tracking=True)
    d.polygon([(745,685),(829,865),(745,823),(661,865)],fill=ICE)
    line(d,'你的位置',1031,768,372,110,PAPER,weight=.039)
    d.ellipse((670,1003,824,1157),outline=GOLD,width=16)
    d.ellipse((708,1041,786,1119),fill=GOLD)
    line(d,'目的地',1031,1080,369,116,PAPER,tracking=True,weight=.039)
    out.save(OUT/'map_key.png')


def hazard():
    out=Image.new('RGB',(1254,1254),STEEL)
    d=ImageDraw.Draw(out)
    d.rectangle((0,0,1254,337),fill=RUBY)
    sign(d,'queue',181,169,265,PAPER,RUBY)
    line(d,'谨防尾随',770,169,800,219,PAPER,tracking=True,weight=.024)
    d.rectangle((0,337,1254,652),fill=BLUE)
    line(d,'通 往',627,494,764,219,PAPER,tracking=True,weight=.024)
    # Grip stamps are compressed to about 2.6:1 in object space.
    for y,flip in [(796,-1),(1094,1)]:
        for dx in [-215,145]:
            x=627+dx*flip
            d.polygon([(x+flip*a,y+b) for a,b in
                       [(-179,-100),(40,-100),(223,0),(40,100),(-179,100),(4,0)]],fill=GOLD)
    out.save(OUT/'doorway.png')


def render():
    s=const('signs','CATALOGUE')
    divs={k: const('signs',k) for k in ('ANNEX','DEPARTMENTS','PUBLIC')}
    units=(SRC/'safe07_signs.gd').read_text('utf8').split('const ROWS=')[1].split('const CATALOGUE')[0]
    units=units.replace('Press.COUNTERS',str(const('print','COUNTERS')))
    for k,rows in divs.items():
        units=units.replace(k,str(rows))
    cuts=json.loads(units)
    s['annex']=2*const('signs','NEW_WINGS')
    cuts['annex']=divs['ANNEX']
    for source,atlas in [('PLANT','facility'),('HALL','hall'),('DETAIL','detail')]:
        s['map_'+atlas]=const('map_key',source)
        cuts['map_'+atlas]=const('map_key','CUTS')
    for which,names in s.items():
        # The enamel scans are source artwork. They share crop keys but
        # not the letterpress, and are never overwritten by a type change.
        if which in ('zones','pathways','wayback'):
            continue
        rows=cuts[which]
        cols=len(names)//(len(rows)-1)
        width={887:1774,1122:1402,1254:1254}[rows[-1]]
        cell=width//cols
        assert cols*(len(rows)-1)==len(names)
        sheet=Image.new('RGB',(width,rows[-1]))
        for i,title in enumerate(names):
            row=i//cols
            tile=plate((cell,rows[row+1]-rows[row]),title,which,i)
            sheet.paste(tile,(cell*(i%cols),rows[row]))
        sheet.save(OUT/(which+'.png'))
    hazard()
    marker()


if __name__=='__main__':
    render()
