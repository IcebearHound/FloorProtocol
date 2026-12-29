"""Movable offices, counterfoil return and witness plates (HY–07)."""
from check_print import ROOT

PLATES = (
    ("intake", "01", "来访登记", "ADMISSIONS", "请出示登记凭证"),
    ("office", "02", "问询记录", "VERIFICATION", "本人签名后留存"),
    ("dispatch", "03", "档案交接", "DISPATCH", "请向西端移交"),
    ("stub", "04", "底联留置", "COUNTERFOILS", "未登记人员止步"),
    ("dead", "乙", "检修终点", "RETURN MAIN", "西干管  /  07-乙"),
    ("listen", "乙", "背对封板", "RETURN MAIN", "听见回敲再转身"),
    ("withdraw", "←", "抽回底联", "WITHDRAW", "注销多余的签名"),
    ("ack", "→", "代为签收", "RECEIVED", "保留两份登记"),
    ("exit", "↑", "原路返回", "EXIT VIA B3", "上行  /  西干管"),
    ("audit", "04", "原件复核", "FILE CONTROL", "仅限本人办理"),
    ("empty", "00", "本层无人", "CLEAR", "点名已经结束"),
    ("next", "01", "等候交接", "WAITING", "等待本人离开"),
)
CUT={p[0]:(1024*(i%2),214*(i//2),1024,214) for i,p in enumerate(PLATES)}
CUT.update({"log":(0,1284,595,764),"copy":(595,1284,595,764),"ruler":(1190,1284,858,764)})


def uv(key):
    x,y,w,h=CUT[key]
    return ((x+6)/2048,(y+6)/2048,(x+w-6)/2048,(y+h-6)/2048)


def issue():
    from wayfinding import BLUE, STEEL, PAPER, INK, RUBY, WARD, GOLD, FILE, Image, ImageDraw, line
    sheet=Image.new('RGB',(2048,2048),PAPER)
    for i,(key,num,title,english,note) in enumerate(PLATES):
        x,y,w,h=CUT[key]
        tile=Image.new('RGB',(w,h),PAPER)
        d=ImageDraw.Draw(tile)
        bg=[BLUE,WARD,STEEL,FILE,STEEL,RUBY,BLUE,RUBY,BLUE,FILE,STEEL,RUBY][i]
        d.rectangle((7,7,w-7,h-7),fill=bg)
        d.rectangle((21,21,190,h-21),fill=PAPER)
        line(d,num,105,105,136,130,bg,latin=num.isdigit(),weight=.014)
        line(d,title,421,85,388,102,PAPER,tracking=True,weight=.017)
        line(d,english,422,167,387,37,PAPER,latin=True,tracking=True,weight=0)
        d.line((655,44,655,171),fill=PAPER,width=2)
        line(d,note,833,101,314,66,GOLD,weight=.02)
        sheet.paste(tile,(x,y))
    for kind in ('log','copy','ruler'):
        x,y,w,h=CUT[kind]
        tile=Image.new('RGB',(w,h),'#faefda' if kind=='log' else '#f5f3ea' if kind=='ruler' else '#e3effd')
        d=ImageDraw.Draw(tile)
        line(d,'槐 荫 片 区   /   夜 间 值 守     HY - 07',w*.5,54,w-98,29,INK,tracking=True,weight=.01)
        d.line((38,87,w-38,87),fill=INK,width=3)
        line(d,{'log':'水准复测记录','copy':'来访登记底联','ruler':'楼梯间沉降观测'}[kind],
             w*.5,154,w-106,72,INK,tracking=True,weight=.02)
        if kind=='ruler':
            rows=[('B1','−06.30','一层核验'),('B2','−10.50','二层监管'),('B3','−14.70','三层运维')]
            for i,(f,z,bay) in enumerate(rows):
                a=237+i*113
                d.rectangle((42,a,199,a+95),fill=(BLUE,WARD,STEEL)[i])
                line(d,f,119,a+46,121,71,PAPER,latin=True,weight=0)
                line(d,z,377,a+46,252,62,INK,latin=True,weight=0)
                line(d,bay,661,a+46,246,52,INK,tracking=True)
            d.line((42,584,w-42,584),fill=INK,width=3)
            line(d,'层高 4.20 米   /   每层两跑，每跑十二级',w*.5,632,w-97,43,INK,weight=.012)
            line(d,'B3 以下无人员通道',w*.5,706,w-132,52,RUBY,weight=.021)
        else:
            rows=[('观测部位','实测标高（米）'),('主梯平台','−08.40'),('主梯平台','−10.50'),
                  ('西干管','−14.70'),('回敲位置','−18.90')] if kind=='log' else [
                      ('办理事项','同号异人'),('核验人','本人'),('被核验人','本人'),('到场人数','壹人'),('签收份数','贰份')]
            d.rectangle((40,233,w-40,593),outline=INK,width=2)
            d.line((255,233,255,593),fill=INK,width=2)
            for i,(name,v) in enumerate(rows):
                a=233+i*72
                if i: d.line((40,a,w-40,a),fill=INK,width=1)
                line(d,name,148,a+35,175,34,INK,weight=.008)
                line(d,v,406,a+35,256,39,RUBY if i>3 else INK,latin=v[0]=='−',weight=.009)
            line(d,'背对检修板，等第二声。' if kind=='log' else '交接之前，须先注销一人。',
                 w*.5,666,w-100,45,RUBY,weight=.016)
        sheet.paste(tile,(x,y))
    sheet.save(ROOT/'last_service/check_carbon.png')


if __name__=='__main__':
    issue()
