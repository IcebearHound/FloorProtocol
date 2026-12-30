"""Frames, hardware and leaf patterns. +Z is the south/east face of a portal."""
from math import pi
from shop import BOTH, O, Q, at, box, panel, paving, grid, rod, press, cable, stock, tint
from plates import sign, NAMES, benchmark, datum, station, safety
from drawing import H, SPIRALS, PNEUMATIC, coords, pencil
from fabric import lintel, etch, pane, band

# Existing task/save IDs survive a change of address. All other openings are identified
# by the drawing's door schedule, not by the English translation of a room.
OCCUPATION = {
    'B1': {4:'dense_back',5:'archive_back',8:'dense',9:'archive',10:'archive_service',
           20:'security',23:'security_back',28:'holding',30:'reception_back',
           33:'reception',34:'screening',35:'entry_side',36:'entry',
           46:'office',49:'office_east',50:'lounge',51:'office_north'},
    'B2': {7:'supply_link',28:'medical_north',34:'medical',38:'medical_east',
           54:'ward_back',60:'ward'},
    'B3': {5:'survey',9:'supply',11:'supply_back',12:'power_service',13:'power',
           15:'power_south',40:'pump',41:'pump_south',42:'pump_east'},
}
# The door finish and its companion colour are structural, not grade filters.
STYLES = {
    'court':('Veneer','eed0aa','55342a','a8793f'),
    'office':('Powder','f5eee0','23334d','385581'),
    'fire':('Powder','9e382e','3a2c32','f0ece1'),
    'night':('Powder','587096','293249','b58e56'),
    'plain':('Powder','8593a6','242e43','d8cfc1'),
    'ward':('Powder','e6e9e9','3d547d','486c9d'),
    'iso':('Powder','e8ddd3','432b2b','af3724'),
    'plant':('Steel','7d8490','242832','e6a528'),
    'freight':('Steel','c5c2bf','292e36','394250'),
    'survey':('Shuttered','ad9f93','372d2a','692b1e'),
    'blind':('Steel','8f9299','272831','56575d'),
}
LEAF_H=2.388


def style_for(dwg,g):
    pair=dwg.names(g)
    names=set(pair)
    if dwg.code=='P' and g.index in (0,1): return 'night'
    if g.gate=='检修封板': return 'blind'
    if names & SPIRALS: return 'fire'
    if 'F1' in pair or 'F2' in pair or '七号梯' in pair: return 'freight'
    if names & {'卫生间','员工盥洗','卫浴','更衣室','更衣','盥洗','西寝室','东寝室','更衣前室','处置室','隔离一室','隔离二室','底片暗室'}:
        return 'plain' if dwg.code!='B4' else 'survey'
    if dwg.code=='B3': return 'plant'
    if dwg.code=='B2':
        if names & {'机务通道','设备廊','负压机房'}: return 'plant'
        return 'iso' if g.x>=60 else 'ward'
    if dwg.code=='B4': return 'survey'
    if names & {'问询室','安保值守室','收容复核','身份待核验室'}: return 'plain'
    return 'court' if g.x<54 and g.kind!='slide' else 'office'


def lever(s,slide):
    # Two-part roses, latch, deadbolt and a bent stainless D-handle.
    x=s*.364
    if slide:
        press('Steel','c2bfbc',(x,.0,.05),(.117,.34,.018),.043)
        press('Rubber','232733',(x,.0,.062),(.089,.299,.014),.037)
        box('Steel','aea99f',(x+s*.02,0,.076),(.026,.228,.018))
        return
    press('Alloy','423e43',(x,-.051,.052),(.075,.207,.018),.031)
    for y in [0,-.11]:
        rod('Steel','aea99e',(x,y,.06),(x,y,.083),.034,12,True)
    rod('Rubber','23242b',(x,-.11,.083),(x,-.11,.086),.012,8,True)
    cable('Steel','dbd4c9',[(x,0,.077),(x,0,.121),(x-.01*s,0,.134),
                             (x-.153*s,0,.147),(x-.171*s,0,.128)],.017,9,caps=True)


def leaf(style,slide,fold=False):
    """A 1 m die; scale across X for the actual clear width. Origin on threshold."""
    m,paint,rim,belt=STYLES[style]
    glazed=style not in ('plain','freight','blind','survey','night')
    art=style in ('court','survey')
    if fold:glazed=True
    if glazed:
        left,right=(-.301,.284) if style in ('ward','iso') else (-.092,.183)
        if fold:left,right=-.356,.356
        lo,hi=1.247,1.967
        for x0,x1,y0,y1 in [(-.5,left,lo,hi),(right,.5,lo,hi),(-.5,.5,.013,lo),(-.5,.5,hi,LEAF_H)]:
            box(m,paint,((x0+x1)*.5,(y0+y1)*.5,0),(x1-x0,y1-y0,.084),
                (x0+.5,1.-y1/LEAF_H,x1+.5,1.-y0/LEAF_H))
        with at(((left+right)*.5,0,0)):
            pane(right-left,lo,hi,-1,rim)
            if style in ('ward','iso'):
                etch(1,0,lo+.17,.007,right-left-.077,.103)
    else:
        box(m,paint,(0,(LEAF_H+.013)*.5,0),(1,LEAF_H-.013,.09))
    for x in [-.49,.49]:
        box('Alloy',rim,(x,1.2,0),(.019,2.397,.104))
    for turn,s in ((0,1),(pi,-1)):
        with at(O,(0,turn,0)):
            if style=='night': continue  # The live brass latch and meal chute own both faces.
            if style=='blind':
                # A service panel rather than an advertised fourth floor.
                for i in range(2):
                    box('Alloy',rim,(0,.662+i*1.082,.047),(.905,1.016,.025))
                    panel('Steel','89888a',(0,.662+i*1.082,.061),(.87,.975))
                for j in range(6):
                    y=.303+j*.064
                    panel('Rubber','22232a',(0,y,.063),(.68,.043))
                    box('Steel','aca8a4',(0,y+.014,.078),(.716,.028,.044))
                for x in (-.383,.383):
                    for y in (.234,1.09,1.306,2.167):
                        rod('Steel','c1c1bf',(x,y,.061),(x,y,.077),.021,6,True)
                continue
            if art:
                for y,h in [(.616,.73),(2.168,.23)]:
                    box('Alloy',rim,(0,y,.052),(.794,h,.025))
                    panel('Veneer',paint,(0,y,.067),(.757,h-.041))
                    panel('Brass','8b6d49',(0,y-h*.488,.069),(.797,.018))
            else:
                for y,h in [(1.063,.129),(.96,.016)]:
                    panel('Powder',belt,(0,y,.049),(.978,h))
            kick=.224 if style!='plant' else .365
            box('Steel','b9b8b5',(0,.06+kick/2,.052),(.937,kick,.014))
            for side in BOTH:
                for y in [.084,.034+kick]:
                    panel('Alloy','69696e',(side*.43,y,.061),(.016,.016))
            if fold:
                # Opposed bogies run on the head track. Narrow dry seals and
                # flush push plates clear the glass even while concertinaed.
                for i in (-1,1):
                    box('Rubber','211f28',(i*.486,1.214,.051),(.029,2.32,.011))
                    for j in (.226,1.122,2.161):
                        rod('Steel','bcc0cb',(i*.476,j-.056,.054),(i*.476,j+.056,.054),.012,8,True)
                box('Steel','bcb6ab',(.0,1.044,.056),(.667,.118,.007))
                panel('Rubber','47494f',(.0,1.044,.061),(.497,.042))
            elif style=='freight':
                for y in [.438,1.838,1.959]:
                    box('Alloy',rim,(0,y,.051),(.962,.068,.027))
                    panel('Steel','c0c2c2',(0,y,.066),(.931,.029))
            else:
                with at((0,1.042,0)): lever(s,slide)
            if not slide:
                for y in [.228,1.458,2.154]:
                    rod('Steel','b8b4b2',(-s*.49,y-.072,.057),(-s*.49,y+.072,.057),.017,8,True)
                if s>0:
                    box('Alloy',rim,(-.283,2.284,.086),(.227,.078,.091))
                    rod('Steel','aeacaa',(-.28,2.327,.103),(-.033,2.346,.172),.012,7)
    box('Rubber','222328',(0,.025,0),(1,.042,.103))


def label(g,dwg,direction,cut,frame):
    other=dwg.names(g)[0 if direction==1 else 1]
    if g.gate=='检修封板':
        if direction==1: sign('管井检修',(0,2.787,.179),width=1.29)
        return
    if g.a<0 or g.b<0:
        outside={('B1',39):'正门电梯',('B1',54):'员工入口',('B2',40):'接诊前厅',
                 ('B3',31):'备用出口',('P',21):'接驳候车'}
        if not other: other=outside.get((dwg.code,g.index),'')
        else: return
    if other=='值班廊' and dwg.code=='B1': other='员工通道'
    if other=='交档廊': other='交档大厅'
    if other=='护理廊': other='隔离病区' if direction<0 else '医护后廊'
    # No opposing "waiting room" plaque on the public side of a counter.
    if other not in NAMES: return
    if g.kind=='gap' and not g.gate and other in ('交档大厅','员工通道','八角观察厅','接驳候车'): return
    large=other in SPIRALS or g.w>1.9
    w=min(g.w+.2,1.45 if large else 1.081)
    sign(other,(0,max(cut+.326,2.726),.196),width=w,deep=large)


def jambs(dwg,g,cut,style,move):
    w=g.w
    _,tone,rim,belt=STYLES[style]
    recess=move in ('slide','lift','dispatch','fold')
    lintel(dwg,w,cut,rim)
    metal='b0b1b3' if style not in ('court','survey') else 'c8aa79'
    for side in BOTH:
        x=side*(w/2+.006)
        box('Alloy',rim,(x,cut*.5,0),(.121,cut,.338))
        box('Steel',metal,(x-side*.047,cut*.5,0),(.025,cut,.36))
        box('Alloy',rim,(x,.126,0),(.165,.251,.366))
        dwg.solid((x,cut*.5,0),(.111,cut,.337),'jamb')
    box('Alloy',rim,(0,cut+.018,0),(w+.14,.123,.319))
    paving('Steel',metal,(0,.006,0),(w,.358))
    for s in BOTH:
        paving('Rubber','48484c',(0,.008,.085*s),(w,.015))
        with at(O,(0,pi if s<0 else 0,0)):
            panel('Steel',metal,(0,cut-.018,.163),(w-.105,.019))
            if move!='gap' and style!='blind':
                # Electric strike, reader and narrow light tube. The actual lens is a child
                # of the moving-door record, never fixed red/green trim.
                x=w/2+.009
                box('Alloy','171d25',(x,1.361,.196),(.146,.285,.074))
                panel('Steel','acaeb0',(x,1.329,.234),(.114,.179))
                if g.gate or recess:
                    for j in range(3):panel('Rubber','1b242f',(x,1.299+j*.029,.236),(.084,.014))
                else:
                    rod('Brass','bc8e49',(x,1.33,.234),(x,1.33,.251),.041,10,True)
                panel('Dial','ffbf57',(x,1.451,.236),(.087,.022))
            if recess:
                box('Alloy',rim,(0,cut+.083,.058),(w+.37,.156,.253))
                panel('Steel',metal,(0,cut+.092,.186),(w+.257,.056))
                panel('Rubber','1c2026',(0,cut+.073,.188),(w+.188,.01))
            label(g,dwg,s,cut,rim)
            if dwg.code=='B2':
                if '单向' in g.gate or g.index in (44,48,49,55,56,57,58,59):
                    for x in (-.206,.206):
                        box('Alloy',rim,(x,2.414,.164),(.024,.213,.04))
                    box('Steel',metal,(0,2.325,.164),(.57,.195,.022))
                if '单向' in g.gate:
                    ahead=s==(-1 if g.index==47 else 1)
                    safety('单向通行' if ahead else '禁止逆行',(0,2.315,.189),.556)
                if g.index in (44,48,49,55,56,57,58,59):
                    title='应急通道' if g.index in (48,49) else '双门联锁'
                    safety(title,(0,2.324,.191),.558)


def identity(dwg,g):
    if dwg.code=='P' and g.index in (0,1): return ('safe_room_left','safe_room_right')[g.index]
    token=OCCUPATION.get(dwg.code,{}).get(g.index,dwg.code.lower()+'_%02d'%g.index)
    return 'door_'+token


def gate(dwg,g,key):
    outer=g.gate.endswith('外门')
    inbound=g.x<42
    # Same four-leaf hydraulic unit, two independently interlocked lanes. The old
    # survey had no exit lane. The pressure clock follows the local outward normal.
    dwg.piece('check_gate',O,0 if outer else pi,label=key+'_frame')
    lintel(dwg,g.w,2.59,'162336')
    for face in BOTH:
        with at(O,(0,0 if face==1 else pi,0)):
            if outer==(face==1):
                title=('↑入区核验' if outer else '入闸') if inbound else ('出闸' if outer else '↑出区核验')
                sign(title,(0,2.927,.571),width=1.904)
                sign('入闸' if inbound else '出闸',(-1.635,1.623,.525),width=.768)
                station(7,(-1.644,1.169,.53),.404)
                safety('双门联锁' if outer==inbound else '禁止逆行',(-1.642,2.04,.55),.718)
            else:
                safety('当心夹手',(1.646,1.444,.444),.433)
                sign('八角观察厅' if face==1 else '来访前厅',(0,2.749,.417),width=1.53)
    for s in BOTH:
        dwg.solid((s*1.622,1.299,.062 if outer else -.062),(1.156,2.604,.763),'pocket')
    dwg.lamp((0,2.473,.876 if outer else -.876),'fff4da',.86,2.72,'lock')
    return [('check_leaf',s*.525,1.29,0.,1.,s*1.083,0.,0.) for s in BOTH]


def can_recess(d,g):
    for room in (g.a,g.b):
        r=d.rooms[room]
        gap=min(g.x-r.l,r.r-g.x) if g.axis=='h' else min(g.z-r.t,r.b-g.z)
        if gap<g.w+.07:return False
    for aperture in d.windows+d.doors:
        if aperture==g or aperture.key!=g.key:continue
        if abs(aperture.run-g.run)<aperture.w*.5+g.w+.074:return False
    return True


def portal(dwg,g):
    key=identity(dwg,g)
    pair=dwg.names(g)
    exterior=min(g.a,g.b)<0
    style=style_for(dwg,g)
    move='slide' if g.kind in ('slide','freight') else 'swing'
    if g.kind=='gap' and not g.gate: move='gap'
    if exterior: move='sealed'
    if dwg.code=='P' and g.index==8: move='dispatch';style='freight'
    if dwg.code=='B1' and g.index==39: move='dispatch';style='freight'
    if g.gate in PNEUMATIC: move='pneumatic'
    if 'F1' in pair: move='lift'
    if dwg.code!='P' and ((move=='slide' and not can_recess(dwg,g)) or g.gate=='转运外门'):
        move='fold'
    cut=2.595 if move=='pneumatic' else 2.94 if move=='gap' else 2.449
    with at(g.pos,(0,g.yaw,0)):
        if move=='dispatch':
            # Both the host roster and the contacts are in safe07_landing.
            # The in-editor placeholder is removed together with its body.
            cut=2.85
        leaves=[]
        width=pencil(g.w-.132)
        if move=='pneumatic':
            leaves=gate(dwg,g,key)
            width=2.1
        else:
            if move=='dispatch':lintel(dwg,g.w,cut,'33333b')
            else:jambs(dwg,g,cut,style,move)
            if move=='gap': return
        if move=='fold':
            part=width*.25
            for side in BOTH:
                for n in (1.5,.5):
                    leaves.append(('atrium_'+style+'_fold',pencil(side*n*part),0.,0.,pencil(part),
                                   0.,pencil(0. if side==-1 else pi),0.))
        elif move!='pneumatic':
            double=width>1.44 or move in ('lift','dispatch','slide','sealed')
            pattern='atrium_'+style+('_hinge' if move=='swing' else '_runner')
            part=width*.5 if double else width
            for s in BOTH if double else [-1]:
                x=s*width*.25 if double else 0.
                turn=0. if s==-1 else pi
                swing=s*g.side*Q if move=='swing' else 0.
                # A side wall as narrow as 200 mm calls for a break-out pair of hinged
                # leaves, never a sheet of steel sliding through a perpendicular corridor.
                motion=s*(part+.041) if move not in ('swing','sealed') else 0.
                if move=='sealed':
                    dwg.piece(pattern,(x,0,0),turn,(part,1.,1.))
                else:
                    leaves.append((pattern,pencil(x),0.,0.,pencil(part),pencil(motion),pencil(turn),pencil(swing)))
            if move=='sealed':
                dwg.solid((0,1.2,0),(width,2.4,.14),'blank')
                return
        if key in dwg.motions: raise ValueError(key)
        candidates=[n for n in pair if n in NAMES]
        title=g.gate or (candidates[0] if candidates else next(n for n in pair if n))
        if move=='dispatch': title='正门电梯' if dwg.code=='B1' else '七号梯'
        dwg.motions[key]=dict(kind=move,label=title,axis=g.axis,pos=g.pos,rotation=pencil(g.yaw),
                              width=width,gate=g.gate,rooms=[g.a,g.b],leaves=leaves,schedule=g.index,fold=g.side if move=='fold' else 0)
