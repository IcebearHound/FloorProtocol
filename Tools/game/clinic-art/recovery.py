"""Fit-out of the old community rehabilitation suite. Work from the same
datum as the ward beds. +Z is out from the wall or along the parallel bars.
"""
from fixtures import *

beech, varnish, honey = 'bd864c','955828','d4a661'
vinyl, piping = '488c80','91bc9e'


def bars():
    # Open-ended parallel bars. Each side is its own body in the plan;
    # neither the feet nor an invisible box span the centre of the aisle.
    slab(varnish,(0,.014,0),(1.134,.028,3.535),.037,G,.004)
    slab(honey,(0,.031,0),(1.112,.009,3.512),.028,G,.002)
    for i in range(-2,3):
        x=i*.196
        box(G,beech,(x,.036,0),(.003,.002,3.456))
    for s in BOTH:
        x=s*.481
        for i in range(-7,8):
            box(M,'754a2c',(s*.303,.037,i*.2),(.117 if i%5==0 else .047,.002,.009))
        for z in (-1.319,0,1.319):
            slab('6a7975',(x,.059,z),(.162,.043,.244),.019,S)
            for j in BOTH:
                cylinder(seam,(x,.081,z+j*.084),.012,.008,S,6)
            cylinder('e2ddc7',(x,.353,z),.038,.569,M,10)
            cylinder(teal,(x,.611,z),.043,.043)
            cylinder(zinc,(x,.798,z),.026,.344,S)
            for i in range(5):
                box(M,dark,(x+s*.026,.681+.042*i,z),(.004,.008,.008))
            rod(S,seam,(x,.548,z),(x+s*.079,.548,z),.012,7)
            rod(M,noir,(x+s*.06,.548,z),(x+s*.093,.548,z),.033,7,True)
            box(S,gray,(x,.927,z),(.076,.037,.187))
        rod(G,beech,(x,.963,-1.737),(x,.963,1.737),.035,12)
        for j in BOTH:
            ball(G,beech,(x,.963,1.737*j),.035,10,6)
            rod(G,varnish,(x,.963,1.644*j),(x,.963,1.657*j),.036,12)
        # Cream cotton grip tape turns yellow where a hand usually rests.
        for i in range(15):
            z=-1.419+.018*i
            rod(F,'d7c8a6' if 2<i<12 else 'eddfbf',(x,.963,z),(x,.963,z+.018),.037,10)


def walker():
    for s in BOTH:
        x=s*.243
        cable(S,zinc,[(s*.264,.031,.218),(x,.804,.152),(x,.882,.134),
                         (x,.882,-.173),(x,.823,-.192),(s*.264,.031,-.217)],.016,9,smooth=2)
        rod(M,dark,(x,.882,-.126),(x,.882,.116),.023,9,True)
        rod(S,zinc,(x,.391,-.205),(x,.391,.188),.014,8)
        for j in BOTH:
            cylinder(rubber,(s*.264,.026,j*.217),.025,.052)
            cylinder(seam,(s*.257,.29,j*.204),.02,.031)
    for y in (.418,.673):
        rod(S,zinc,(-.246,y,-.203),(.246,y,-.203),.016,9)
    with at((0,.683,-.2)):
        box(M,teal,O,(.187,.069,.041))
        box(M,cream,(0,0,.023),(.134,.035,.006))


def plinth():
    # Low, wide PT couch with stitched vinyl, wedge and a loose knee roll.
    for i in BOTH:
        for j in BOTH:
            x,z=i*.914,j*.488
            box(M,cream,(x,.238,z),(.067,.438,.067))
            box(M,rubber,(x,.038,z),(.074,.076,.074))
        box(M,seam,(i*.914,.233,0),(.06,.054,.967))
        box(M,gray,(0,.397,i*.493),(1.949,.081,.052))
    slab(cream,(0,.456,0),(2.018,.05,1.121),.059)
    slab(vinyl,(0,.518,0),(2.041,.108,1.164),.073,F,.015)
    slab(piping,(0,.547,0),(2.042,.005,1.165),.075,F,.001)
    with at((.716,.65,-.031),(0,.024,-.19)):
        press(F,'6c9987',O,(.454,.161,.718),.043,.011,3)
    with at((-.571,.676,.029),(0,.143,0)):
        rod(F,'c29a63',(0,0,-.325),(0,0,.325),.103,16,True)
        for s in BOTH:
            ring(F,cream,(0,0,.314*s),.102,.004,16,5)


def ladder():
    for s in BOTH:
        x=s*.435
        box(G,beech,(x,1.174,0),(.065,2.138,.139))
        for y in (.213,2.092):
            box(S,gray,(x,y,-.075),(.074,.149,.104))
            box(S,gray,(x-s*.067,y,-.115),(.148,.128,.026))
            for j in BOTH: cylinder(seam,(x-s*.118,y+j*.043,-.1),.011,.013,S,6)
        for y in (1.848,2.159):
            box(G,varnish,(x,y,.022),(.066,.048,.092))
    for i in range(11):
        y=.228+i*.176
        rod(G,honey,(-.416,y,.023),(.416,y,.023),.021,10)
    for s in BOTH:
        box(G,beech,(s*.435,2.18,.138),(.066,.113,.251))
    rod(G,beech,(-.439,2.186,.235),(.439,2.186,.235),.025,11)


def wheel():
    # A simple wall-mounted shoulder wheel with indexed mounting holes.
    x=0
    box(M,cream,(x,1.513,.033),(.17,1.073,.073))
    for i in range(14):
        box(M,seam,(.039,1.049+i*.073,.074),(.012,.019,.008))
    box(M,teal,(0,1.485,.092),(.202,.212,.083))
    rod(S,zinc,(0,1.485,.013),(0,1.485,.173),.044,10)
    with at((0,1.485,.159)):
        ring(M,'477d82',O,.463,.023,36,8)
        for i in range(6):
            with at(O,(0,0,.232+i*pi/3)):
                rod(S,zinc,O,(0,.465,0),.012,7)
                if i==4:
                    rod(M,varnish,(0,.381,0),(0,.381,.114),.022,9,True)
                    ball(M,beech,(0,.381,.114),.023,8,5)
        rod(S,gray,(0,0,0),(0,0,.042),.073,14,True)
        rod(M,deep,(0,0,.042),(0,0,.048),.037,12,True)


MODULES.update(walker=walker,plinth=plinth,ladder=ladder)
