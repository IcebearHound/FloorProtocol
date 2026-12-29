"""HY07 stair enamel, lift notices and site survey datums. Pillow via wayfinding."""
from wayfinding import OUT, BLUE, STEEL, PAPER, INK, RUBY, WARD, GOLD, FILE, Image, ImageDraw, line, sign

FLOORS = [('B1','核验登记','ADMISSIONS','−06.30',BLUE),('B2','监管隔离','ISOLATION','−10.50',WARD),
          ('B3','机电运维','PLANT','−14.70',STEEL),('B4','留置底联','COUNTERFOILS','−18.90',FILE)]
STAIR = [('主梯  A','中庭 · 医务'),('西梯  W','卷宗 · 医务'),('西梯  C','人事 · 密档'),
         ('中梯  D','冷链 · 泵房'),('东梯  E','隔离 · 检修廊'),('西梯  C','人事 · 密档'),
         ('货梯  1','交收 · 人事'),('货梯  2','净水 · 回流')]
NOTES = [
    ('货梯自动往返','站到黄框内，候门关闭',BLUE),('门区禁停','人员及货物请离开门缝',RUBY),
    ('基准标高','±0.000  为室外地坪',STEEL),('中间平台','每层两跑  ·  每跑十二级',BLUE),
    ('检修终点','西干管  07-乙    /    禁止堆物',STEEL),('注意高差','非作业人员不得下行',RUBY),
    ('底联移交','一人一号  ·  凭原件注销',FILE),('原路返回','上行  B3    /    西干管',BLUE),
    ('内线问询','记录室    /    室内全程录音',FILE),('负压缓冲','先关外门再开内门',WARD),
    ('运行记录','水泵值守    /    每两小时抄表',STEEL),('双路供电','停电后严禁触碰母排',RUBY),
    ('返程回执','办结后交值班员存查',BLUE),('再核一次','确认登记照片为本人',FILE),
    ('封存号段','零时以后只进不出',RUBY),('通风机房','检修步道    /    保持通畅',STEEL)]
DEPTHS=['−06.30','−08.40','−10.50','−12.60','−14.70','−16.80','−18.90','−21.00']


def issue():
    sheet=Image.new('RGB',(2048,2048),PAPER)
    for i,(name,zh,en,depth,paint) in enumerate(FLOORS):
        tile=Image.new('RGB',(512,512),paint)
        d=ImageDraw.Draw(tile)
        for c in (19,493):
            for r in (19,493):
                d.ellipse((c-4,r-4,c+4,r+4),fill='#b1bbc9')
        line(d,name,256,155,360,256,PAPER,latin=True,weight=.003)
        line(d,zh,256,353,384,88,PAPER,tracking=True,weight=.018)
        d.rectangle((37,414,475,417),fill=PAPER)
        line(d,en,163,459,239,43,PAPER,latin=True,weight=0)
        line(d,depth,387,458,157,45,GOLD,latin=True,weight=0)
        sheet.paste(tile,(512*i,0))
    for index,(code,places) in enumerate(STAIR):
        tile=Image.new('RGB',(512,192),INK)
        d=ImageDraw.Draw(tile)
        line(d,code,256,61,421,90,PAPER,tracking=True,weight=.018)
        line(d,places,256,144,404,57,GOLD,tracking=True,weight=.019)
        sheet.paste(tile,(512*(index%4),512+192*(index//4)))
    for index,(t1,t2,bg) in enumerate(NOTES):
        tile=Image.new('RGB',(512,176),PAPER)
        d=ImageDraw.Draw(tile)
        d.rectangle((6,6,505,169),outline=bg,width=5)
        d.rectangle((8,8,503,97),fill=bg)
        line(d,t1,256,52,434,77,PAPER,tracking=True,weight=.019)
        line(d,t2,256,132,441,48,INK,tracking=True,weight=.013)
        sheet.paste(tile,(512*(index%4),896+176*(index//4)))
    for i,v in enumerate(DEPTHS):
        tile=Image.new('RGB',(512,224),'#e3d6b8')
        d=ImageDraw.Draw(tile)
        line(d,'水准点   /   07 · '+('%02d'%(i+1)),256,43,438,54,INK,weight=.01)
        d.line((26,85,486,85),fill=RUBY,width=5)
        line(d,v,250,154,393,113,'#77241f',latin=True,weight=0)
        sheet.paste(tile,(512*(i%4),1600+224*(i//4)))
    sheet.save(OUT/'section.png')


if __name__=='__main__':
    issue()
