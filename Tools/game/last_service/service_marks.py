"""Second HY-07 press: department nameplates, cabinet tickets and registers.
Metre scale set in the shop. Same local fonts as check_print. No Blender dependency.
"""
from functools import lru_cache
from check_print import ROOT, INK, MILK, OCHRE, RUBY, BLUE

SKY = "#4673a6"
GOLD = "#ffbd36"
BROWN = "#804829"
LEAD = "#35393f"
RED = "#b43028"
PLATES = (
    ("line", "←", "来访登记", "VISITOR REGISTRATION", BLUE),
    ("return", "↑", "电梯回程", "RETURN TO LIFT", BLUE),
    ("records", "06", "底片交收", "NEGATIVE TRANSFER", BROWN),
    ("compare", "07", "影像复核", "IMAGE VERIFICATION", BROWN),
    ("well", "07", "观察井", "OBSERVATION SHAFT", INK),
    ("empty", "00", "候检人数", "PERSONS WAITING", INK),
    ("pass", "B", "设备检修廊", "SERVICE PASSAGE", LEAD),
    ("pipe", "07", "回水立管", "RETURN MAIN", "#205295"),
    ("room1", "01", "隔离观察", "ISOLATION", SKY),
    ("room2", "02", "隔离观察", "ISOLATION", SKY),
    ("supply", "B", "备件领用", "SPARE PARTS", BLUE),
    ("cold", "+4", "冷链留存", "COLD STORAGE", SKY),
    ("guard", "01", "监控值班", "SURVEILLANCE", BLUE),
    ("pump", "P", "循环水泵", "CIRCULATING PUMP", INK),
    ("run", "02", "泄压回路", "RELIEF LINE", RED),
    ("power", "G", "低压配电", "MAIN DISTRIBUTION", LEAD),
    ("clerk", "C", "档案移交", "RECORDS OFFICE", BROWN),
    ("stairs", "←", "内勤通道", "STAFF ACCESS", BLUE),
    ("kitchen", "T", "夜班留餐", "NIGHT SHIFT", BROWN),
    ("switch", "B", "备用电源", "STANDBY", RED),
)
CUT = {row[0]: (1024*(i%2), 156*(i//2), 1024, 156) for i, row in enumerate(PLATES)}
CUT.update({
    "transfer": (0,1560,432,488), "record": (432,1560,376,488),
    "danger": (808,1560,407,488), "card": (1215,1560,473,228),
    "leak": (1215,1788,473,260), "file": (1688,1560,360,148),
    "water": (1688,1708,360,156), "lock": (1688,1864,360,184)
})


def uv(key):
    x,y,w,h=CUT[key]
    return ((x+6)/2048,(y+6)/2048,(x+w-6)/2048,(y+h-6)/2048)


def draw():
    from PIL import Image, ImageDraw, ImageFont

    @lru_cache(None)
    def font(pt,latin):
        face=ImageFont.truetype(str(ROOT/'fonts'/('Oswald-Variable.ttf' if latin
                                   else 'NotoSansCJKsc-Regular.otf')),pt)
        if latin:
            face.set_variation_by_axes([590])
        return face

    def stamp(x,y,s,pt,color=INK,weight=1,space=0,latin=False):
        face=font(pt,latin)
        text=list(s) if space else [s]
        left,top,right,base=face.getbbox(s)
        x-=(right+left+(len(text)-1)*space)*.5
        for ch in text:
            pen.text((round(x),round(y-(top+base)*.5)),ch,font=face,fill=color,
                     stroke_width=weight,stroke_fill=color)
            x+=face.getlength(ch)+space

    def card(key,paper=MILK):
        nonlocal pen
        x,y,w,h=CUT[key]
        tile=Image.new('RGB',(w,h),paper)
        pen=ImageDraw.Draw(tile)
        return tile,(x,y)

    sheet=Image.new('RGB',(2048,2048),INK)
    pen=None
    for key,no,title,sub,tint in PLATES:
        tile,pt=card(key,tint)
        badge=GOLD if tint in (LEAD,INK) else MILK
        pen.rectangle((14,14,184,141),badge)
        if no in ('←','↑'):
            pts=[(-52,0),(-2,-48),(10,-36),(-18,-9),(52,-9),(52,9),(-18,9),(10,36),(-2,48)]
            pen.polygon([(95+x,78+y) if no=='←' else (98-y,78+x) for x,y in pts],fill=tint)
        else:
            stamp(99,77,no,112 if len(no)<3 else 88,tint,0,2,True)
        stamp(586,54,title,73,MILK,2,31)
        stamp(583,118,sub,26,MILK,0,6,True)
        pen.line((972,21,972,133),badge,2)
        for i in range(5):
            pen.rectangle((982,28+i*23,998,35+i*23),badge)
        sheet.paste(tile,pt)

    tile,pt=card("transfer","#f2e8ce")
    stamp(216,48,"卷宗移交签收单",43,BROWN,1,5)
    stamp(215,103,"HY   /   07       01 - 072",29,INK,0,4,True)
    for i,s in enumerate(["登记台","核验窗","观察厅","交档人"]):
        y=155+58*i
        pen.rectangle((28,y-29,402,y+29),outline=BROWN,width=2)
        pen.line((152,y-29,152,y+29),BROWN,2)
        stamp(90,y,s,30,BROWN,1)
        stamp(268,y,["07","07","07",""][i],30,BLUE,0,2,True)
    stamp(201,417,"留　存　联",30,BROWN)
    pen.ellipse((301,341,402,442),outline=RUBY,width=5)
    stamp(351,390,"作废",29,RUBY,2)
    sheet.paste(tile,pt)

    tile,pt=card("record")
    stamp(186,47,"交接班记录",37,BLUE,1,8)
    for i in range(8):
        y=86+i*44
        pen.rectangle((26,y,349,y+44),outline=INK,width=2)
        if i<6:
            stamp(85,y+22,"23:%02d"%(30+i*2),23,INK,0,2,True)
            stamp(233,y+22,["当值  确认","检查封签","零位  复核","来访人员","单人进舱","双人出舱"][i],
                  23,RED if i==5 else INK,0,2)
    pen.line((149,86,149,438),INK,2)
    sheet.paste(tile,pt)

    tile,pt=card("danger",GOLD)
    pen.polygon([(50,288),(203,29),(357,288)],fill=INK)
    pen.polygon([(80,270),(203,63),(327,270)],fill=GOLD)
    pen.polygon([(212,95),(180,183),(216,171),(181,249),(245,146),(209,158),(248,95)],fill=INK)
    stamp(202,344,"当心触电",56,INK,2,11)
    stamp(204,424,"禁止带电操作",33,INK,1,5)
    sheet.paste(tile,pt)

    tile,pt=card("card")
    pen.rectangle((0,0,473,66),BLUE)
    stamp(236,33,"隔离  /  床头卡",35,MILK,1,7)
    stamp(76,142,"07",92,BLUE,0,1,True)
    for i,t in enumerate(("入科　 23:37","姓名　 待核实","家属　 未登记")):
        stamp(288,102+i*44,t,27,INK,0,1)
    sheet.paste(tile,pt)

    tile,pt=card("leak",GOLD)
    stamp(236,59,"上 方 渗 水",51,INK,2,11)
    pen.line((28,106,444,106),INK,4)
    stamp(236,161,"待修  /  07 - 乙",46,INK,2,5)
    stamp(236,222,"MAINTENANCE REQUEST  0707",22,INK,0,2,True)
    sheet.paste(tile,pt)

    for k,t,sub,tint in [("file","原始底片","06   /   07",BROWN),
                         ("water","回  水","DN 150   P - 07",BLUE),
                         ("lock","禁止合闸","有人工作",RED)]:
        tile,pt=card(k)
        h=tile.height
        pen.rectangle((6,6,353,h-7),outline=tint,width=7)
        stamp(182,h*.359,t,47,tint,2,7)
        stamp(183,h*.742,sub,31,tint,1,5,k!="lock")
        sheet.paste(tile,pt)
    sheet.save(ROOT/'last_service/check_service.png',compress_level=9)


if __name__=='__main__':
    draw()
