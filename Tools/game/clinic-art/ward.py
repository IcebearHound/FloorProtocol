"""Hardware on the patient rooms, separate from the public counters."""
from fixtures import *


def slider(side):
    # Double sliding door parked against the far wall. The leaves
    # clear the timber crash rail and don't reduce the stretcher opening.
    with at(scale=(side,1,1)):
        box(M,'496786',(.957,2.219,.102),(4.038,.159,.116))
        box(S,gray,(.957,2.137,.141),(4.029,.017,.073))
        box(M,'dce4eb',(.957,2.243,.167),(4.046,.113,.022))
        for j in range(2):
            x=1.473+j*.916
            with at((x,0,.158)):
                box(M,'accee7',(0,1.079,0),(.91,2.09,.07))
                for s in BOTH:
                    box(S,seam,(.446*s,1.08,.031),(.025,2.102,.022))
                    box(M,cream,(.411*s,1.08,.039),(.008,2.079,.008))
                box(M,'56799c',(0,.193,.039),(.87,.298,.013))
                box(S,zinc,(0,.099,.051),(.869,.126,.012))
                box(M,'6e5139',(0,.87,.044),(.87,.099,.014))
                box(M,'cc9966',(0,.876,.056),(.866,.071,.014))
                # Obscured wired light and rubber glazing bead.
                press(M,seam,(-.079,1.552,.044),(.296,.664,.014),.035,.003)
                press(S,'c8d6d2',(-.079,1.552,.056),(.27,.637,.011),.027,.003)
                press(M,'79999b',(-.079,1.552,.064),(.232,.603,.009),.021,.003)
                for i in range(3):
                    box(M,'acc5bc',(-.079,1.434+i*.035,.07),(.228,.011,.002))
                if j==0:
                    press(S,gray,(-.341,1.116,.047),(.117,.319,.018),.017,.003)
                    pull(-.341,1.116,.059,.227,True)
        # Small bed-call indicator with an unlit red lens.
        box(M,cream,(0,2.393,.094),(.287,.101,.084))
        press(M,'80524a',(0,2.394,.143),(.227,.062,.037),.024,.005)


def foot_tag(number):
    # Hang a small punched card from the existing bed's curved steel bar.
    # Numbers read from the aisle, even with the curtains partly closed.
    for s in BOTH:
        x=s*.081
        cable(S,zinc,[(x,1.18,.041),(x,1.309,.028),
                      (x,1.309,-.031),(x,1.243,-.033)],.004,7,smooth=2)
    press(M,deep,(0,1.131,.038),(.296,.186,.012),.009,.003)
    plate('b'+str(number),(-.04,1.13,.046),.18,.154)
    box(M,bone,(.089,1.13,.045),(.079,.157,.005))
    for i in range(3):
        box(M,blue if i else wine,(.091,1.183-i*.046,.049),(.052,.009,.002))


def bed_linen(number):
    # The original cot, mattress, solids and two shared surfaces remain
    # intact. Fit the new linen to the frame's measured 2.15 x 1.12 m AABB.
    # Local +Z runs from the headboard towards the tag, Y up.
    phase=(number-11)*1.734
    under='dde1d7'
    slab(under,(0,.908,0),(1.086,.141,2.006),.062,F,.019)
    # A slightly hollow cotton pillow with a lip around the seam.
    def pillow(u,v):
        x,z=2*u-1,2*v-1
        loft=(1-x**6)*(1-z**6)
        dent=.031*exp(-12*(x**2+z**2)) if number in [12,18] else 0
        y=1.095+.168*loft-.033*z+.007*sin(x*19+phase)*z**4-dent
        return V((.488*x*(1-.106*z**8),y,-.686+.305*z*(1-.09*x**8)))
    grid(F,'f3f1e8',(14,10),pillow)
    for n,edge in [(14,lambda u:pillow(u,0)),(10,lambda u:pillow(1,u)),
                   (14,lambda u:pillow(1-u,1)),(10,lambda u:pillow(0,1-u))]:
        def gusset(u,v):
            p=edge(u)
            return (p.x*(1.-.044*v),mix(p.y,.95,v),p.z)
        grid(F,'d8ddd5',(n,1),gusset,reverse=True)
        cable(F,'cbd6cc',[edge(i/n) for i in range(n+1)],.006,5)
    # A cotton fold at the head, longer on 18. Along the sides the weight
    # falls away from the square mattress into a softly undulating hem.
    turnback=-.55 if number==18 else -.399+.054*sin(phase)
    def drape_at(u,v):
        t=2*u-1
        hang=max(0.,(abs(t)-.80)*5)
        x=.632*t-(.041 if t>0 else -.041)*hang**2
        waves=sin(24*v+4*t+phase)
        z=mix(turnback+.043*sin(t*3+phase),1.014,v)
        y=1.043+.015*waves+.007*sin(v*41+t*14)+.013*cos(t*pi)
        y-=.317*hang**2+.044*v**10
        y+=.024*hang*sin(29*v)+.051*exp(-((v-.064)/.049)**2)
        x+=.011*hang*waves
        return V((x,y,z))
    grid('Art_coverlet',WHITE,(20,20),drape_at)
    for v in (0,1):
        def hem(u,k):
            p=drape_at(u,v)
            return (p.x*(1-.026*k),p.y-k*.086,p.z+(.018 if v else -.018)*sin(k*pi))
        grid(F,'e0e4d6',(20,3),hem,reverse=v==0)
    for u in (0,1):
        cable(F,'d8e0d6',[drape_at(u,i/20) for i in range(21)],.005,5)
    with at((0,0,1.058)): foot_tag(number)


def privacy(width,drawn):
    # A roller shade in the reveal, with its own caps and beaded pull.
    # The original upper panes sit between 1.224 m and 2.273 m.
    y=2.306
    rod(M,'b6c8bc',(-width*.5,y,0),(width*.5,y,0),.033,10)
    for s in BOTH:
        box(S,gray,(s*width*.5,y,-.021),(.023,.091,.142))
    box(F,'dfe4eb',(0,y-drawn*.5,.021),(width-.028,drawn,.015))
    box(M,cream,(0,y-drawn+.039,.033),(width-.028,.014,.005))
    box(S,zinc,(0,y-drawn,.025),(width,.032,.032))
    if width>1.:
        x=width*.5+.049
        cable(F,'dedecb',[(x,2.29,.003),(x,1.643,.011),(x+.041,1.643,.011),(x+.041,2.29,.003)],.003,5)
        box(M,gray,(x+.021,1.659,.01),(.053,.041,.013))


def cardigan():
    # Same faded russet wool as on the training-room poster. This one
    # was left on a visitor's chair, facing out through the window.
    path=[(.529,-.239),(.631,-.238),(.839,-.261),(.883,-.236),(.893,-.19),
          (.876,-.158),(.813,-.149),(.601,-.127),(.502,-.113),(.499,.015)]
    def draped(u,v):
        y,z=path[round(v*(len(path)-1))]
        t=u*2-1
        return (t*(.174+.018*cos(v*tau)),y+.018*t*t+.011*sin(t*8)*abs(v-.5),
                z+.011*sin(3*t*pi+1.45*v)-.036*t*t*(1-v))
    for flip in (True,False):
        grid(F,lambda u,v: '654632' if v>.94 or v<.07 else tint('883b2b',.84+.14*cos(u*16)),
             (14,len(path)-1),draped,reverse=flip)
    for y,z in ((.579,-.239),(.698,-.246),(.814,-.256)):
        rod(M,mahogany,(0,y,z-.009),(0,y,z+.009),.009,7,True)
    for s in BOTH:
        cable(F,'803529',[(s*.144,.852,-.204),(s*.221,.777,-.205),
                            (s*.239,.495,-.236),(s*.22,.314,-.138)],
            [.062,.059,.045,.039],9,caps=True,smooth=2)


def basin_under_bed():
    # Blue-edged enamel washbasin, stored beneath a steel bed frame.
    lathe(M,'dcdcd2',[(.002,.116,.116),(.012,.137,.137),(.126,.19,.19),
                      (.127,.179,.179),(.024,.132,.132),(.023,.002,.002)],18)
    with at((0,.127,0),(Q,0,0)):
        ring(M,'274573',O,.188,.009,18,5)
    with at((.012,.082,.014),(0,.19,.211)):
        slab('c1d4d1',O,(.204,.06,.127),.051,F)
