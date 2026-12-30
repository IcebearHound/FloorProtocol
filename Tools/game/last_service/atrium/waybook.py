"""The issued wall sheet is a reduced print of this very survey. North up.
A framed plan and its 'here' locator are physical meshes; no offscreen camera.
The service opening on the works sheet is deliberately printed as a solid bay.
"""
from math import pi
from shop import Q, BOTH, at, ring, rod, box, panel, press, WHITE
from plates import NAMES
from drawing import SPEC, LIFTS, SPIRALS, merged, portions

# Which way a visitor faces on leaving each of the principal stairs.
SITES = {
    'P':  [('接驳候车',34.06,21.136,0.)],
    'B1': [('来访前厅',30.138,46.366,Q), ('内勤走廊',81.01,11.866,pi)],
    'B2': [('换班前室',2.442,11.86,pi), ('医护后廊',38.81,11.866,pi)],
    'B3': [('西干管',3.012,11.866,pi), ('双梯前室',39.24,11.866,pi), ('水务内廊',81.41,11.866,pi)]
}
TITLES = {'P':'接驳候车','B1':'B1 核验交档','B2':'B2 医疗隔离','B3':'B3 机电运维'}
# Main hall, records, staff, hospital and plant: three live alarm circuits
# sampled at each station. Install the lens rail below the public signs.
PILOTS = {
    'B1':[(42.,39.307,0.),(30.158,25.071,Q),(15.624,9.143,0.),
          (55.681,11.84,pi),(75.333,9.142,0.)],
    'B2':[(23.136,11.846,pi),(46.073,11.842,pi),(49.568,38.852,pi),
          (66.599,11.849,pi),(76.538,27.157,0.)],
    'B3':[(17.412,9.157,0.),(47.214,9.159,0.),(62.348,9.151,0.),(75.447,26.841,pi)]
}
INK='223655'
RED='a52e19'
SHADE={'file':'e7ceb0','dry':'e7c49c','guard':'c4cdd8','staff':'ded1b5','log':'dfbb92',
       'sick':'c4d4e2','clean':'dce3e8','ward':'cbdbef','plant':'ddc6a2',
       'lock':'eda768','wet':'afcce1','shade':'c9c4c1','blind':'979493','no':'a6a19c'}
ONE_WAY={'入闸外门':-1,'入闸内门':-1,'出闸内门':1,'出闸外门':1,
         '穿戴单向':1,'脱卸单向':-1,'洗消单向':-1}


def badge(title,x,y,z,w,h,vertical=False):
    page,crop=NAMES[title]
    with at((x,y,z),(0,0,Q if vertical else 0)):
        panel(page,WHITE,(0,0,0),(w,h),crop)


def locator(d,x,z):
    # 1.83 × 1.22 m folded paper mounted under a bevelled chrome channel.
    w,h=1.83,1.22
    press('Alloy','39404c',(0,0,.022),(w+.096,h+.096,.049),.028,.009)
    panel('AtrDirectory',WHITE,(0,0,.049),(w,h))
    for s in BOTH:
        box('Steel','a9abac',(0,s*(h/2+.008),.049),(w+.023,.026,.038))
        box('Steel','a9abac',(s*(w/2+.011),0,.049),(.029,h+.049,.038))
        for j in BOTH:
            rod('Brass','be9e70',(s*.932,j*.62,.064),(s*.932,j*.62,.071),.01,9,True)
    badge(TITLES[d.code],.46,.505,.051,.392,.082)
    sw,sh=(SPEC[d.code][n] for n in ('width','height'))
    k=min(1.65/sw,.764/sh)

    def xy(u,v):
        return (u-sw/2)*k,.014-(v-sh/2)*k

    def stroke(u,v,a,b,tone=INK,depth=.051):
        x,y=xy(u,v)
        panel('Powder',tone,(x,y,depth),(a*k,b*k))

    for r in d.rooms:
        title=r.title
        color=SHADE.get(r.cat)
        if color: stroke(r.x,r.z,r.w,r.d,color,.05)
        if r.cat in ('blind','no') or title=='07-乙': continue
        u,v=xy(r.x,r.z)
        if title in LIFTS or title in SPIRALS or title=='七号梯':
            lift=title in LIFTS or title=='七号梯'
            rect=(704/1536,865/1024,790/1536,954/1024) if lift else (430/1536,870/1024,518/1536,949/1024)
            panel('AtrDirectory',WHITE,(u,v+.019,.052),(.048,.048),rect)
            v-=.031
        vertical=r.w<5. and r.d>=6.
        long=(r.d if vertical else r.w)-.466
        span=min(.154,k*long)
        if span<.07 or title.endswith('廊') and span<.13:continue
        badge(title,u,v,.053,span,span*.215,vertical)
    for edge,lengths in d.edges.items():
        axis,place=edge
        for lo,hi in merged(lengths):
            for a,b in portions(lo,hi,d.breaks[edge]):
                if b-a<.005: continue
                if axis=='h':stroke((a+b)*.5,place,b-a+.16,.221)
                else:stroke(place,(a+b)*.5,.221,b-a+.16)
    for g in d.windows:
        across=g.axis=='h'
        for s in BOTH:
            stroke(g.x if across else g.x+s*.12,g.z+s*.12 if across else g.z,
                   g.w if across else .089,.089 if across else g.w,'42608e')
    for g in d.doors:
        if g.gate=='检修封板':
            stroke(g.x,g.z,g.w+.21,.241)
            continue
        if g.gate not in ONE_WAY: continue
        u,v=xy(g.x,g.z)
        with at((u,v,.055),(0,0,g.yaw-Q*ONE_WAY[g.gate])):
            panel('AtrDirectory',WHITE,(0,0,0),(.044,.022),(975/1536,881/1024,1102/1536,941/1024))
    u,v=xy(x,z)
    ring('Oil',RED,(u,v,.059),.016,.003,24,5)
    rod('Oil',RED,(u,v,.055),(u,v,.061),.009,18,True)


def post(d,r):
    for i,(room,x,z,yaw) in enumerate(SITES.get(d.code,())):
        if r.title!=room: continue
        assert r.inside(x,z)
        with at((x,1.682,z),(0,yaw,0)):
            locator(d,x,z)
            d.flag('map_'+d.code+'_'+str(i),(0,0,.071))
            box('Alloy','544f4b',(0,.726,.081),(1.523,.083,.172))
            box('Lamp','fff3df',(0,.691,.118),(1.403,.015,.079))
            d.lamp((0,.557,.566),'ffefca',.326,1.86,'work')
    if r.index: return
    for i,(x,z,yaw) in enumerate(PILOTS.get(d.code,())):
        y=2.991 if d.code=='B1' and i==0 else 2.059
        d.flag('pilot_'+d.code+'_%02d'%i,(x,y,z),yaw)
