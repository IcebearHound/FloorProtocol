"""The enamel dies are complete ImageGen originals. Crop in UV, never retype the signs."""
from shop import BOTH, O, at, box, panel, press, rod, Q
import math

# Measure each row: the porcelain borders intentionally do not snap to a uniform grid.
SHEETS = [
    ('foyer03', [0,141,282,424,565,687,810,939,1086],
        ["档案后廊","库区廊","交档廊","值守后廊","员工廊","内勤走廊","值班廊","门禁","洁净廊","缓冲","净廊","医护内廊","医护廊","供给廊","护理廊","转运廊"]),
    ('worksway03', [0,140,278,417,557,696,828,956,1086],
        ["F2 井道","F2 底坑","西干管","设备廊","送修廊","中廊","维护廊","检修廊","机修廊","水务内廊","巡检廊","泵房维护廊","住宿廊","用餐廊","行李等候","候诊"]),
    ('serial03', [0,136,271,412,544,681,815,951,1086],
        ["01 进水泵","02 进水泵","01 回流泵","02 回流泵","01 备用机组","02 备用机组","主配电盘","保险丝领用",
         "高压进线","动力回路","照明回路","应急供电","禁止合闸","有人工作","值班电话","备用联络器"]),
    ('way03', [0,145,287,425,562,686,811,942,1086],
        ["←来访登记","原始回执→","←交档大厅","员工通道→","←货梯","主梯→","←柜后内廊","安保值守→",
         "←来访出口","寄存处→","↑入区核验","↑出区核验","←医护区","隔离病区→","←诊疗室","处置室→"]),
    ('route03', [0,144,278,416,552,675,803,930,1086],
        ["←电气间","水泵房→","←设备仓","备用配电→","←电话交换","运行控制→","↑备用出口","↑机务通道",
         "←行李登记","医务检查→","←住宿区","餐厅→","↑安置区","↑七号梯","↑原路返回","↑底联签收"]),
    ('latch03', [0,146,295,441,580,721,843,966,1086],
        ["旧办公室","储藏间","移交","收货前室","换班前室","医护后廊","隔离前室","隔离廊",
         "担架转运","应急闸","检修前室","废弃风道","装卸廊","电气廊","电缆廊","管井检修"]),
    ('desk03', [0,135,273,408,543,679,815,949,1086],
        ["07 问询登记","08 原始回执","01 收件","02 复核","03 出楼封存","04 退号存根","入闸","出闸",
         "玻璃核验室","来访前厅","交档大厅","八角观察厅","B-07 寄存","正门电梯","来访核验","员工入口"]),
    ('staff03', [0,148,293,436,575,710,834,952,1086],
        ["卷宗分拣","密集档案库","授权档案室","调卷室","柜后内廊","安保值守室","门禁机房","身份待核验室",
         "收容复核","问询室","人事科","内线机房","通信配线","员工休息室","茶水间","更衣前室"]),
    ('clinic03', [0,140,282,425,566,703,824,954,1086],
        ["接诊前厅","分诊","诊疗室","处置室","留观一室","留观二室","留观前室","治疗准备",
         "更衣室","洗手穿戴","医护值班","备药室","物资接收","洁净备货","洁净库","医务冷链"]),
    ('ward03', [0,146,291,437,576,713,839,962,1086],
        ["隔离病区","护理站","清洁前室","防护储备","穿戴间","担架接收","一室前室","隔离一室",
         "二室前室","隔离二室","洗消","脱卸","转运缓冲","污物间","医用供氧","负压机房"]),
    ('works03', [0,139,278,422,562,691,818,949,1086],
        ["设备仓","备件领用","进线间","开关室","备用配电室","发电机房","机组控制","维修更衣",
         "运行控制室","电话交换室","通风机房","净水机房","进水泵房","回流机组","旁路泄压","机修间"]),
    ('proof03', [0,146,288,435,566,690,812,934,1086],
        ["复核 01","复核 02","复核 03","复核 04","复核 05","回执库","底片暗室","原件留存",
         "沉降观测梯","总闸间","水准前廊","底片内廊","投影复核廊","底联签收室","回程廊","复核门"]),
    ('annex03', [0,147,296,445,593,715,844,965,1086],
        ["接驳候车","行李寄存","01 行李登记","02 医务检查","入区门禁","七号梯","安置前厅","值守直线",
         "西寝室","东寝室","盥洗","卫生间","餐厅","配餐间","后厨","机线室"]),
    ('cores03', [0,136,273,409,545,678,814,947,1086],
        ["B1 核验交档","B2 医疗隔离","B3 机电运维","A 主梯","W 西梯","C 西跑","D 东跑","07-乙 检修",
         "E 检修梯","F1 货梯","F2 担架专梯","备用出口","工作人员通道","双梯前室","交接窗","机务通道"]),
]
NAMES = {}
for page, edges, names in SHEETS:
    for ix, word in enumerate(names):
        x = (ix % 2) * 724
        i = ix // 2
        NAMES[word] = ('Atr' + page[:-2].title(), ((x+6)/1448, (edges[i]+4)/1086,
                        (x+718)/1448, (edges[i+1]-4)/1086))
for alias, title in {
    '担架转运廊':'担架转运', '更衣':'更衣室', '03 封存':'03 出楼封存', '04 存根':'04 退号存根', '原始回执':'08 原始回执',
    '交档厅':'交档大厅', 'C 梯':'C 西跑', 'D 梯':'D 东跑', 'F1':'F1 货梯', 'F2':'F2 担架专梯',
    '07-乙':'07-乙 检修', '员工通道':'工作人员通道', '员工盥洗':'盥洗','卫浴':'盥洗',
}.items():
    NAMES[alias] = NAMES[title]


def rect(index, xs, ys, gutter=4):
    row, col = divmod(index, len(xs)-1)
    return ((xs[col]+gutter)/xs[-1], (ys[row]+gutter)/ys[-1],
            (xs[col+1]-gutter)/xs[-1], (ys[row+1]-gutter)/ys[-1])


def note(index):
    return rect(index, [0,362,724,1086], [0,454,909,1448], 6)


MACHINE_DIES = {
    'AtrImpeller': ([0,266,519,772,1024], ['01 进水泵','02 进水泵','01 回流泵','02 回流泵'], .465, .015),
    'AtrSwitchgear': ([0,260,515,771,1024], ['01 备用机组','02 备用机组','主配电盘','保险丝领用'], .478, .011),
}
for m,(edges,titles,*_) in MACHINE_DIES.items():
    for index,word in enumerate(titles):
        NAMES[word] = m, rect(index,[0,1536],edges,3)


def machine(name,m,uv,w,deep):
    # Matched hex heads sit on the photographed washers. Zinc trim is a
    # separate pressed return, so an oblique light grazes the rim.
    _,_,offset,radius = MACHINE_DIES[m]
    h=w/5.89
    lip=.061 if deep else .026
    press("Alloy","3c3b43",(0,0,lip*.478),(w+.038,h+.036,lip),.022,.004,3)
    press("Steel","b6aea1",(0,0,lip),(w+.012,h+.014,.017),.022,.004,3)
    press(m,"ffffff",(0,0,lip+.009),(w,h,.006),.018,.001,4,uv)
    for s in BOTH:
        u=s*w*offset
        rod("Steel","4f453f",(u,0,lip+.01),(u,0,lip+.015),radius*w,12,True)
        rod("Steel","9b8868",(u,0,lip+.014),(u,0,lip+.023),radius*w*.823,6,True)
        box("Alloy","33343c",(u,-h*.432,-.043),(.037,.052,.134))
    if deep:
        box('Lamp','fff3c8',(0,-h*.544,lip-.027),(w*.852,.009,.049))


def sign(name, xyz, yaw=0., width=1.16, pendants=0., deep=False, return_name=None):
    material, die = NAMES[name]
    w, h = width, width*.196
    thick = .065 if deep else .024
    with at(xyz,(0,yaw,0)):
        if material in MACHINE_DIES:
            machine(name,material,die,w,deep)
            return
        if pendants:
            for side in BOTH:
                x = side*w*.379
                rod('Steel','9ba2ac',(x,h*.48,0),(x,h*.5+pendants,0),.013,8)
                box('Steel','595b5f',(x,h*.5+pendants-.021,0),(.102,.042,.097))
            box('Alloy','343a42',(0,0,0),(w+.038,h+.036,.103))
        else:
            box('Alloy','353a43',(0,0,thick*.48),(w+.014,h+.022,thick))
        for side in (BOTH if pendants else (1,)):
            if side<0 and not return_name: continue
            plate, ink = NAMES[return_name] if side < 0 else (material,die)
            with at(O,(0,math.pi if side<0 else 0,0)):
                d = .052 if pendants else thick
                box('Steel','c5bec0',(0,0,d+.003),(w+.005,h+.006,.01))
                panel(plate,'ffffff',(0,0,d+.011),(w,h),ink)
                if deep:
                    box('Lamp','fff3c8',(0,-h*.53,d-.04),(w*.88,.009,.054))

def datum(n):
    return rect(n,[0,418,836,1254],[0,418,836,1254],4)


def benchmark(n,p,w=.53,yaw=0.):
    # A raised backing makes the edge visible at grazing angles.
    with at(p,(0,yaw,0)):
        box('Alloy','48474a',(0,0,.011),(w+.01,w+.01,.021))
        panel('AtrDatum','ffffff',(0,0,.023),(w,w),datum(n))


def device(n):
    return rect(n,[0,419,837,1254],[0,419,822,1254],4)


def station(n,p,w,yaw=0,depth=.029):
    with at(p,(0,yaw,0)):
        box('Alloy','54575f' if n!=5 else 'cdc1aa',(0,0,depth/2),(w,w,depth))
        panel('AtrVideo' if n==6 else 'AtrFitting','ffffff',(0,0,depth+.002),(w,w),device(n))

def service(n):
    return rect(n,[0,512,1024,1536],[0,342,683,1024],4)


def notice(n):
    return rect(n,[0,543,1086],[0,724,1448],4)


def screen(n):
    return rect(n,[0,483,965,1448],[0,361,723,1086],5)


def photo(n):
    return rect(n,[0,768,1536],[0,512,1024],5)


SAFETY=['低姿通行','禁止逆行','双门联锁','单向通行','当心夹脚','当心夹手','呼叫货梯','应急通道']


SERVICE_NAMES=['接驳梯','来访核验','转运站台','交档入口','转运原件','后方联络','接应专线','原物寄存']


def safety(name,p,w=.48,turn=0.):
    """Pressed, vitreous-enamel pressure-lock instruction plate."""
    service_plate=name in SERVICE_NAMES
    die=rect(SERVICE_NAMES.index(name) if service_plate else SAFETY.index(name),
             [0,768,1536],[0,270,548,796,1024] if service_plate else [0,256,512,768,1024],3)
    h=w/3.
    with at(p,(0,turn,0)):
        press('Alloy','433f41',O,(w+.005,h+.004,.022),.015,.002,4)
        press('AtrIntake' if service_plate else 'AtrInterlock','ffffff',(0,0,.012),(w,h,.006),.014,.001,4,die)
        for u in BOTH:
            for v in BOTH:
                x,z=u*w*.466,v*h*.408
                rod('Steel','8f877e',(x,z,.015),(x,z,.021),w*.011,9,True)
                panel('Alloy','5b584f',(x,z,.0212),(w*.017,w*.0032))
