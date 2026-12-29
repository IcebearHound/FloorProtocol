"""HY-07 / the depth return. 4580 mm grid. +Z faces the aisle.
The windows are fixed to the corridor. The rooms and the people in them
can move independently, making the gap at the glazing visible in parallax.
"""
from observation import *
from checkpoint import camera, hatch, recorder
import carbon_roll as carbon

PARCHMENT = 'eadfcb'
SHELL = 'f2eee7'
OXBLOOD = '8d312a'
MARINE = '2e476c'
SLATE = '384456'
PLINTH = '363440'
BEACH = 'b78c63'
ZINC = 'c6c6ce'


def carbon_sign(key,p,w,pad=.012):
    _,_,sw,sh=carbon.CUT[key]
    h=w*(sh-12)/(sw-12)
    if pad:
        press('Steel',ALLOY,V(p)-Z*(pad+.003),(w+pad*2,h+pad*2,2*pad),pad,pad*.3)
    if key in ('log','copy','ruler'):
        panel('Counterfoil',WHITE,p,(w,h),carbon.uv(key),(5,3))
    else:
        rows = [0,173,343,513,683,844,1024]
        row,col = divmod([s[0] for s in carbon.PLATES].index(key), 2)
        trim = ((col*768+4)/1536,(rows[row]+4)/1024,
                (col*768+764)/1536,(rows[row+1]-4)/1024)
        panel('Transom',WHITE,p,(w,h),trim,(5,3))


def copy(atlas,p,w):
    _,_,sw,sh=carbon.CUT[atlas]
    paving('Counterfoil',WHITE,p,(w,w*(sh-12)/(sw-12)),carbon.uv(atlas))


def sash():
    # Recessed aluminium inspection panel with a porcelain night shutter box,
    # twin safety lines at standing eye height and a folded stainless sill.
    box('Grey',SHELL,(0,.486,0),(4.579,.971,.201))
    box('Grey',SHELL,(0,2.644,0),(4.579,.415,.202))
    for i in BOTH:
        x=i*2.115
        box('Grey',SHELL,(x,1.696,0),(.35,1.591,.202))
        for dy in [.548,1.422,2.361]:
            rod('Steel',ZINC,(x,dy,.094),(x,dy,.123),.013,7,True)
    for i in range(4):
        x=(i-1.5)*1.144
        box('Grey','bcc5d6',(x,.511,.108),(1.136,.694,.031))
        box('Steel',WHITE,(x,.889,.116),(1.136,.063,.042))
        box('Grey',PLINTH,(x,.093,.121),(1.14,.186,.076))
    for s in BOTH:
        x=s*1.926
        box('Steel',ZINC,(x,1.697,0),(.108,1.544,.293))
        box('Rubber',SLATE,(x-.061*s,1.697,.002),(.016,1.42,.075))
        box('Grey',SLATE,(0,1.696+s*.746,0),(3.874,.086,.192))
        box('Steel',BONE,(0,1.696+s*.741,.099),(3.895,.035,.058))
    box('Glass',PANE,(0,1.7,0),(3.741,1.406,.014))
    for i in [1.132,1.171]:
        box('Grey',BONE,(0,i,.009),(3.73,.012,.006))
    for x in [-1.06,1.06]:
        box('Steel',WHITE,(x,1.709,.031),(.055,1.451,.113))
        box('Grey',SLATE,(x,1.709,.089),(.019,1.452,.012))
    box('Steel',WHITE,(0,.961,.151),(4.015,.054,.193))
    box('Rubber',COAL,(0,.94,.240),(3.977,.018,.027))
    for x in [-1.386,1.386]:
        grille((x,.486,.129),.761,.419,14)
    box('Grey',SLATE,(0,2.562,.095),(3.977,.203,.259))
    for z in [.115,.186]:
        box('Steel',ZINC,(0,2.454,z),(3.798,.02,.032))
    for s in BOTH:
        box('Dial','ffcd73',(s*1.774,2.553,.228),(.237,.039,.018))
        box('Rubber',INK,(s*2.016,1.403,.138),(.057,.341,.06))
        for delta in [-.141,.141]:
            box('Steel',ALLOY,(s*2.016,1.403+delta,.179),(.043,.031,.034))


def binders(p,n,rows):
    with at(p):
        w=n*.084+.068
        h=rows*.37+.079
        box('Grey',BLUE,(0,h*.5,-.187),(w,h,.035))
        for s in BOTH:
            box('Grey',BONE,((w*.5-.014)*s,h*.5,0),(.029,h,.392))
        for j in range(rows+1):
            box('Grey',BONE,(0,j*.37+.034,0),(w,.039,.398))
            if j==rows: continue
            for i in range(n):
                if (i+3*j)%13==6: continue
                with at(((i-(n-1)*.5)*.084,j*.37+.058,rand(-.006,.025))):
                    tint=pick(('8a5337','c8a478','e6d2a3','8c451e',MARINE))
                    box('Paper',tint,(0,.159,0),(.081,.32,.321))
                    box('Paper',BONE,(0,.201,.163),(.061,.122,.006))
                    for k in range(3):
                        box('Paper',SLATE,(0,.229-k*.017,.168),(.044,.006,.002))
                    box('Grey',INK,(0,.054,.162),(.021,.019,.003))


def office():
    box('Grey','cec9c1',(0,-.099,-2.301),(4.576,.194,4.604))
    box('Grey','ded8ce',(0,2.921,-2.298),(4.576,.179,4.596))
    for i in range(7):
        z=-(i+.5)*.655
        box('Grey',SLATE,(0,2.826,z),(4.575,.017,.015))
        box('Grey','8b8582',(0,.0,z),(4.575,.009,.009))
        x=-z-2.29
        box('Grey',SLATE,(x,2.829,-2.3),(.016,.011,4.6))
    for s in BOTH:
        box('Grey',SHELL,(2.24*s,1.441,-2.3),(.095,2.899,4.6))
        box('Rubber',SLATE,(2.23*s,1.441,0),(.124,2.883,.079))
        box('Steel',WHITE,(2.23*s,1.441,.038),(.048,2.886,.034))
    box('Grey',PARCHMENT,(0,1.422,-4.519),(4.571,2.867,.149))
    box('Grey',BEACH,(0,.548,-4.429),(4.432,1.096,.043))
    box('Grey',OXBLOOD,(0,1.112,-4.38),(4.432,.049,.052))
    box('Grey',PLINTH,(0,.095,-4.395),(4.432,.19,.072))
    # Veneer door with a narrow wired vision light in the back corner.
    with at((-1.455,0,-4.302)):
        box('Grey',MARINE,(0,1.128,0),(1.211,2.256,.147))
        box('Grey',BEACH,(0,1.086,.061),(1.026,2.168,.116))
        box('Steel',ALLOY,(0,.239,.129),(.918,.332,.017))
        press('Grey',MARINE,(0,1.578,.131),(.538,.666,.039),.049)
        press('Grey',SLATE,(0,1.578,.156),(.466,.581,.036),.043)
        for k in range(12):
            box('Steel',ZINC,(0,1.33+.044*k,.183),(.417,.012,.033))
        for k in [.83,1.143]:
            rod('Steel',WHITE,(.389,k,.13),(.389,k,.212),.018)
        rod('Steel',ZINC,(.389,.793,.214),(.389,1.192,.214),.019,8,True)
    binders((1.438,.007,-4.117),14,6)
    strip((0,2.631,-1.419),1.711,color='ffefd2',hang=.109)
    strip((0,2.631,-3.319),1.234,color='fce8cf',hang=.109)
    # Frozen time on all four clocks: the second hand is not a new prop.
    with at((.072,2.07,-4.345)):
        rod('Grey',OXBLOOD,(0,0,-.125),(0,0,.021),.286,32,True)
        rod('Paper',SHELL,O,(0,0,.026),.256,32,True)
        for i in range(12):
            with at(rot=(0,0,i*pi/6)):
                box('Grey',SLATE,(0,.213,.033),(.014,.047,.009))
        line('Rubber',INK,(0,0,.039),(.051,.163,.039),.023)
        line('Rubber',INK,(0,0,.039),(-.032,.121,.039),.033)
        line('Grey',RED,(-.019,-.212,.052),(.003,.058,.052),.012)
    with at((0,0,-1.658)):
        # A 900 mm clear passage to the right and room behind for a person.
        box('Grey',BEACH,(-.161,.472,0),(2.658,.904,.671))
        box('Grey',MARINE,(-.161,.122,.291),(2.683,.231,.116))
        box('Grey',SHELL,(-.161,.931,0),(2.754,.073,.785))
        box('Steel',ZINC,(-.161,.915,.401),(2.73,.033,.021))
        for i in range(4):
            x=-1.16+i*.67
            box('Grey',PARCHMENT,(x,.497,.351),(.65,.597,.027))
            pull((x,.616,.367),.115)
        with at((-.996,.966,0),(0,-.214,0)):
            # Cream mini CRT turned just far enough to see a repeat of
            # the round seal fitted to the actual reception counter.
            press('Grey',SHELL,(0,.046,-.046),(.447,.094,.313),.035)
            press('Grey','d1c7ac',(0,.275,-.05),(.561,.429,.385),.042)
            press('Grey',SHELL,(0,.275,.142),(.583,.459,.124),.041)
            press('Rubber',SLATE,(0,.291,.206),(.478,.324,.029),.026)
            sign('seal',(0,.291,.229),.427,False)
            cable('Rubber',COAL,[(0,.176,-.229),(.197,.02,-.239),(.211,.0,-.476),(.215,-.615,-.49)],.008)
        with at((.254,.975,.021),(0,.136,0)):
            copy('copy',O,.247)
        with at((.787,.969,-.09)):
            for i in range(4):
                with at((0,i*.038,0),(0,rand(-.1,.1),0)):
                    box('Paper',pick((BEACH,SHELL,BAND)),(0,.019,0),(.279,.037,.391))
            ticket((0,.153,0),.258,'record')
    # Off-centre bench and safety decoration at the base of the sash.
    with at((1.807,0,-1.191),(0,-Q,0)):
        steel_seats(O,2)
    with at((-2.114,1.776,-1.187),(0,Q,0)):
        carbon_sign("log",O,.439)
    for s in BOTH:
        rod('Steel',WHITE,(1.407*s,.001,-.625),(1.407*s,.781,-.625),.026)
        rod('Steel',ZINC,(1.407*s,.023,-.625),(1.407*s,.066,-.625),.166,12,True)
    cable('Grey','a62f2c',[(-1.407,.773,-.625),(-.531,.51,-.625),(.531,.51,-.625),(1.407,.773,-.625)],.024)


def inspection():
    # 3100 mm aperture. A flush access panel, no handle or visible door
    # track from the near side. The benchmark is attached to the masonry.
    box('Grey','b0ada8',(0,1.413,0),(3.09,2.811,.151))
    for i in range(5):
        x=(i-2)*.617
        box('Grey','e6e0d4',(x,1.423,.076),(.611,2.801,.051))
        box('Grey','929499',(x,.594,.102),(.609,1.171,.03))
        box('Grey',PLINTH,(x,.113,.124),(.608,.217,.061))
        for j in (.354,1.073,1.269,2.523):
            for s in BOTH:
                rod('Steel',SLATE,(x+s*.243,j,.089),(x+s*.243,j,.126),.009,6,True)
    box('Grey',SLATE,(0,1.194,.112),(3.083,.093,.052))
    box('Paper',YELLOW,(0,1.206,.142),(3.084,.041,.009))
    for s in BOTH:
        x=s*1.232
        grille((x,.646,.124),.368,.42,14)
        box('Steel',ZINC,(x,2.163,.124),(.115,.508,.065))
        for dy in [-.184,0,.184]:
            rod('Steel',COAL,(x,2.163+dy,.144),(x,2.163+dy,.167),.015,6,True)
    carbon_sign('dead',(0,1.718,.163),1.856,.022)
    with at(rot=(0,pi,0)):
        box('Grey',SLATE,(0,1.44,.083),(3.082,2.792,.041))
        for i in range(3):
            box('Steel',ZINC,(0,.436+.983*i,.151),(3.041,.086,.143))


def return_desk():
    # Two live lever heads are fitted separately. Each side has an optical
    # reader, a paper slot, a shallow stainless return and a stop bezel.
    box('Grey',MARINE,(0,.528,0),(4.578,1.055,.704))
    box('Grey','d9c5ad',(0,.991,.083),(4.551,.074,1.056))
    box('Steel',WHITE,(0,1.023,.095),(4.562,.036,1.037))
    box('Rubber',INK,(0,.067,.349),(4.574,.131,.128))
    box('Glass',PANE,(0,1.769,-.096),(4.44,1.486,.024))
    for s in BOTH:
        x=2.234*s
        box('Steel',ALLOY,(x,1.953,-.08),(.114,1.86,.179))
        box('Grey',SLATE,(x*.646,1.953,-.077),(.063,1.864,.119))
        for i in range(3):
            with at(((.381+.741*i)*s,0.,.37)):
                box('Grey','ba946b',(0,.547,.022),(.727,.751,.059))
                box('Steel',ALLOY,(0,.86,.054),(.529,.018,.017))
                if i==2: grille((0,.503,.056),.473,.36,11)
        with at((.724*s,1.046,.134)):
            press('Grey',SHELL,(0,.087,.109),(.903,.166,.427),.041)
            press('Grey',SLATE,(0,.192,-.036),(.852,.327,.207),.026)
            press('Rubber',INK,(0,.255,.082),(.454,.069,.036),.021)
            press('Steel',WHITE,(0,.209,.107),(.478,.023,.136),.009)
            box('Grey',BAND if s<0 else OXBLOOD,(0,.098,.317),(.841,.108,.053))
            with at((0,.192,.226),(-Q,0,0)):
                press('Steel',ALLOY,O,(.414,.164,.064),.057)
                press('Rubber',INK,(0,0,.02),(.376,.144,.039),.049)
            for a in BOTH:
                rod('Steel',WHITE,(.357*a,.259,.074),(.357*a,.259,.097),.023,8,True)
            for x in [-.316,.316]:
                for j in range(5):
                    box('Grey',COAL,(x,.179,.141+.03*j),(.083,.012,.011))
        caption='withdraw' if s<0 else 'ack'
        carbon_sign(caption,(s*.724,1.585,.012),1.132,.019)
        with at((1.836*s,1.142,-.093)):
            box('Steel',WHITE,O,(.687,.219,.051))
            box('Rubber',SLATE,(0,0,.029),(.598,.151,.041))
            grille((0,.01,.057),.393,.112,7)
    with at((0,1.786,-.052)):
        talk()
    box('Grey',SHELL,(0,2.66,-.057),(4.573,.427,.37))
    box('Steel',ALLOY,(0,2.453,-.06),(4.567,.043,.455))
    carbon_sign('stub',(0,2.692,.186),1.485,.019)
    strip((0,2.389,.072),1.831,True,'fff8dc')
    with at((-1.816,1.053,.289),(0,.09,0)):
        ticket(O,.291,'record')
    with at((1.846,1.054,.237),(0,-.144,0)):
        copy('copy',O,.319)


def stamp_button():
    with at(rot=(-Q,0,0)):
        press('Steel',ALLOY,O,(.359,.121,.061),.05)
        press('Grey',BONE,(0,0,.031),(.328,.094,.039),.038)
    for i in range(5):
        box('Grey',SLATE,((i-2)*.032,.052,0),(.011,.007,.068))


def turn():
    # Marker frame. Fasteners, coved kick plates, detector strip and
    # terminals, clear on both sides of a 2.97 metre corridor.
    for side in BOTH:
        x=side*1.603
        box('Grey','9c826a',(x,1.41,0),(.224,2.814,.261))
        box('Steel',WHITE,(x,1.408,0),(.263,2.81,.177))
        box('Grey',SLATE,(x,1.268,0),(.211,2.539,.286))
        for front in BOTH:
            box('Grey',BONE,(x,1.234,.147*front),(.137,2.46,.029))
            box('Steel',ZINC,(x,.26,.169*front),(.172,.518,.051))
            for y in [.148,.496,1.221,2.092]:
                rod('Grey',SLATE,(x,y,.147*front),(x,y,.199*front),.009,6,True)
    box('Grey',SLATE,(0,2.645,0),(3.349,.398,.296))
    for yaw in [0,pi]:
        with at(rot=(0,yaw,0)):
            box('Grey',SHELL,(0,2.65,.149),(3.167,.299,.062))
            carbon_sign('exit' if not yaw else 'audit',(0,2.653,.212),1.173,.013)
    for s in BOTH:
        box('Dial','ffd284',(s*1.292,2.406,0),(.231,.068,.177))
    strip((0,2.376,0),1.81,True,'fff4e2')
    for side in BOTH:
        box('Steel',WHITE,(0,.004,.077*side),(3.092,.009,.049))
        box('Rubber',INK,(0,.01,.077*side),(2.967,.006,.016))


MODELS={'check_sash':sash,'check_bay':office,'check_panel':inspection,
        'check_return':return_desk,'check_button':stamp_button,'check_turn':turn}
