"""HY07 — the last level staff. Metric 1.74 m landing after 12 risers.
Local -X goes down; the sleeve, step lamps and instrument all index from
the leading nosing. A closing endcap is a part, not a second hallway.
"""
from returns import *
from stairwell import wall_light

CLINKER='a46e54'
TERRA='8d5038'
BISQUE='f4e7d1'
CHALK='c2b7a4'
SLIP='75322b'
RAIN='657eae'
WET='58504e'
PEWTER='838690'
RUBBER='342f2c'
SCALE='ad8448'


def survey(k,p,w,h=None,back=True):
    i,j=k%2,k//2
    cuts=[0,222,444,665,887]
    uv=((887*i+4)/1774,(cuts[j]+4)/887,(887*i+883)/1774,(cuts[j+1]-4)/887)
    h=h or .247*w
    if back:
        press('Steel',ALLOY,V(p)-Z*.019,(w+.023,h+.023,.034),.014,.002)
    panel('Station',WHITE,p,(w,h),uv,(4,2))


def datum(p):
    with at(p):
        # Heavy vitreous-enamel floor number and an independent level indicator.
        press('Steel',FERROUS,(-.443,1.59,.023),(.687,.69,.062),.018,.004)
        panel('Storey',WHITE,(-.443,1.59,.059),(.661,.666),
              (631/1254,631/1254,1250/1254,1250/1254),(5,5))
        press('Grey','c8c0b2',(.359,1.59,.04),(.779,.656,.126),.041,.009)
        press('Steel',SLATE,(.359,1.528,.107),(.714,.401,.036),.025)
        press('Rubber','271f1f',(.359,1.496,.13),(.642,.245,.022),.015)
        survey(0,(.359,1.811,.118),.603,.144)
        for x in [.028,.687]:
            for y in [1.329,1.866]:
                rod('Steel',ALLOY,(x,y,.097),(x,y,.13),.013,8,True)
                box('Oil',FERROUS,(x,y,.13),(.018,.003,.002))
        # Segments are driven by the game. Fixed sign, decimal and SI unit.
        box('Lamp','ff6426',(.112,1.496,.145),(.052,.011,.005))
        ball('Lamp','ff6426',(.367,1.43,.145),(.009,.009,.003),8,4)
        for i in range(3):
            box('Steel',WHITE,(.575+i*.024,1.449,.146),(.008,.055,.005))
        box('Steel',WHITE,(.598,1.478,.146),(.054,.009,.005))
        for j in range(10):
            box('Steel',ZINC,(.357,1.667+j*.005,.131),(.524,.002,.021))
        box('Grey',BISQUE,(.365,1.236,.08),(.378,.059,.067))
        for x in [.294,.437]:
            box('Steel',SLATE,(x,1.159,.082),(.033,.138,.029))
        # Brass benchmark and hanging plumb bob. They really project.
        survey(1,(.386,.951,.11),.428)
        rod('Steel',SLATE,(.361,.84,0),(.361,.84,.156),.048,10,True)
        rod('Steel',SCALE,(.361,.84,.155),(.361,.84,.193),.031,10,True)
        box('Steel','fed597',(.361,.84,.197),(.066,.006,.009))
        box('Steel','fed597',(.361,.84,.197),(.006,.066,.009))
        with at((0,2.34,.028)):
            wall_light()


def damp_course():
    # The wall, tile courses and nosings use the same uninterrupted pitch.
    # Three different clay glazes keep the emergency red legible in dry light.
    for sign in BOTH:
        z=sign*1.55
        box('Plaster','e0d6c1',(-2.61,.354,z),(5.22,5.156,.158))
        for left,right,hi,lo,n in [(0.,-3.48,0.,-2.1,12),(-3.48,-5.22,-2.1,-2.1,6)]:
            def band(finish,col,start,h,edge,fr=0.,to=1.):
                # Use a skewed tile sheet. The expansion joints remain vertical.
                d=right-left
                def corner(u,v):
                    a=mix(fr,to,u)
                    return (left+d*a, mix(hi,lo,a)+start+h*(1.-v),z-sign*edge)
                grid(finish,col,(1,1),corner,reverse=sign<0)
            band('Grey','4e3830',-.135,1.31,.091)
            for k in range(n):
                for j in range(4):
                    tone=pick(('b07255','a8694f','ad6e52','965b46','b27c5b','a86d52'))
                    band('Tiles',tone,j*.26+.012,.255,.094,fr=(k+.008)/n,to=(k+.992)/n)
            for level,h,c in [(.0,.116,'573728'),(.126,.021,'cfaa85'),
                              (1.035,.149,'77382a'),(1.108,.012,'ffe9c4'),(1.121,.017,'a97b4d')]:
                band('Grey',c,level,h,.099)
            band('Plaster',BISQUE,1.194,1.75,.087)
            for n2 in range(2):
                edge=.189+n2*.027
                r=.043 if n2==0 else .017
                y=2.369+.115*n2
                rod('Steel',SLIP if not n2 else PEWTER,(left,hi+y,z-edge*sign),(right,lo+y,z-edge*sign),r,8)
            # Exposed joints in the hard render and a conduit clamp.
            for t in [.386,.875]:
                x=mix(left,right,t)
                y=mix(hi,lo,t)
                if n>6:
                    box('Grey','c5bcae',(x,y+1.779,z-.085*sign),(.007,1.134,.008))
                    box('Steel',PEWTER,(x,y+2.419,z-.176*sign),(.029,.245,.191))
        # Riser inset, starting and finishing the pitch.
        for x,y in [(0.,.0),(-3.48,-2.1)]:
            box('Grey',BISQUE,(x-.07,y+1.42,z-.092*sign),(.139,2.85,.102))
            box('Steel',SLATE,(x-.07,y+.547,z-.159*sign),(.071,1.22,.031))
    box('Stone','bba994',(-4.35,-2.19,0),(1.74,.18,3.108))
    for n in range(6):
        box('Grey','908372',(-4.35,-2.099,(-2.5+n)*.489),(1.738,.002,.006))
    for n in range(3):
        box('Grey','857867',(-3.77-.58*n,-2.099,0),(.006,.002,2.902))
    for s in BOTH:
        box('Paper','efac38',(-4.35,-2.096,1.151*s),(1.739,.004,.033))
        box('Grey','774738',(-4.35,-2.096,1.202*s),(1.739,.005,.052))
    # Dissimilar marks on opposite sides of each landing.
    datum((-4.35,-2.10,-1.447))
    with at((-4.35,-2.10,1.447),(0,pi,0)):
        box('Steel',SLATE,(0,1.642,.035),(1.016,1.113,.069))
        works_notice(2,(0,1.657,.095),.939)
        for x in [-.645,.645]:
            box('Steel',ALLOY,(x,1.877,.053),(.053,1.166,.069))
            for y in [1.418,1.524,2.169,2.275]:
                box('Steel',SLIP,(x,y,.097),(.069,.034,.049))
    # Serrated grip plates, kept flush for all accessible paths.
    for x in [-3.547,-5.14]:
        box('Steel',FERROUS,(x,-2.096,0),(.092,.008,2.264))
        for dz in range(32):
            box('Steel',ZINC,(x,-2.09,(dz-15.5)*.069),(.076,.006,.022))


def overhead():
    line('Plaster','cdc7bd',(0,3.014,0),(-3.48,.914,0),.304,3.10)
    box('Plaster','cec6b5',(-4.35,.925,0),(1.74,.344,3.10))
    for x,y in [(0.,0.),(-3.48,-2.1)]:
        box('Grey',SLATE,(x-.048,y+2.748,0),(.096,.21,2.939))
        for z in (-.714,.714):
            box('Steel',ALLOY,(x-.058,y+2.678,z),(.177,.188,.136))
    for z in [-.56,-.417,.55]:
        color=PEWTER if z<0. else SLIP
        rod('Steel',color,(0,2.667,z),(-3.48,.567,z),.042,9)
        rod('Steel',color,(-3.48,.567,z),(-5.22,.567,z),.042,9)
    with at((-2.077,1.407,.797),(0,0,.543),(1.,1.,.673)):
        box('Steel',SLATE,O,(.281,.12,1.584))
        box('Steel',ALLOY,(0,-.067,0),(.225,.041,1.526))
        for z in [-.307,.307]:
            box('Lamp','f5ebdb',(0,-.09,z),(.169,.019,.577))
    # Suspended caution box on the short landing. Different legends on
    # the uphill and downhill faces, not mirrored arrows.
    with at((-4.35,-2.10,0),(0,pi*.5,0)):
        press('Steel',SLATE,(0,2.284,0),(1.177,.326,.133),.023)
        for s in BOTH:
            box('Steel',ALLOY,(s*.389,2.583,0),(.014,.463,.017))
            with at((0,2.284,s*.071),(0,pi if s<0 else 0,0)):
                tablet(2 if s==1 else 3,O,1.115,.28,False)
        box('Lamp',MILK,(0,2.115,0),(.936,.012,.066))


def sounding():
    damp_course()
    overhead()
    # Black rubber soles, toes pointing up the flight. The lit parts of
    # the tread markers are written by the local viewer.
    for i in range(12):
        x=-(i+.424)*.29
        y=-(i+.5)*.175
        s=1 if i%2==0 else -1
        with at((x,y+.006,s*.137),(0,-pi*.5+s*.056,0)):
            for j in range(5):
                box('Oil',WET,(0,0,(j-3.42)*.027),(.114 if j else .083,.003,.021))
            box('Oil',WET,(0,0,.073),(.088,.003,.067))
        for sign in BOTH:
            box('Steel',FERROUS,(x,y+.003,sign*.969),(.056,.009,.36))
            box('Grey','975426',(x,y+.008,sign*.969),(.041,.004,.315))


def bulkhead():
    box('Grey','d9c8b5',(0,1.431,-.087),(3.08,2.873,.174))
    box('Grey',TERRA,(0,.601,.022),(3.08,1.202,.045))
    for j in range(6):
        x=(j-2.5)*.491
        box('Grey',SLATE,(x,.561,.083),(.484,1.057,.084))
        grille((x,.538,.122),.377,.733,11)
    for s in BOTH:
        box('Steel',PEWTER,(s*1.188,1.42,.077),(.201,2.84,.153))
        box('Steel',SLATE,(s*1.188,1.414,.165),(.172,2.81,.065))
        for j in range(8):
            rod('Steel',ZINC,(s*1.188,.206+j*.333,.197),(s*1.188,.206+j*.333,.221),.017,8,True)
    press('Steel',SCALE,(0,1.823,.066),(2.24,1.24,.131),.056,.009)
    press('Grey',SLATE,(0,1.823,.133),(2.17,1.173,.016),.033)
    survey(6,(0,2.077,.177),1.696)
    tablet(3,(0,1.561,.177),1.696)
    with at((0,2.538,.028)):
        wall_light()


MODELS={'check_sounding':sounding,'check_bulkhead_end':bulkhead}
