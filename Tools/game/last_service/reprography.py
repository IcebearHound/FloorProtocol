"""HY-07 | Reprographics, file trays and the signature window."""
from observation import *


def clerk():
    # Timer rings and alarm plunger. The moving mechanism and numeric
    # transfers use the known clock centre and are fitted in WardEscapement.
    with at((-2.183,2.206,2.19)):
        rod('Grey',DEEP,(0,0,-.094),(0,0,.05),.327,40,True)
        rod('Paper',BONE,(0,0,.048),(0,0,.057),.302,44,True)
        ring('Steel',WHITE,(0,0,.058),.317,.019,44,7)
        for i in range(60):
            with at(rot=(0,0,i*pi/30)):
                box('Paper',RED if i==0 else INK,(0,.277,.06),(.009 if i%5 else .016,.022 if i%5 else .041,.003))
    with at((-3.476,1.37,6.35)):
        rod('Rubber',INK,O,(0,.031,0),.093,24,True)
        lathe('Steel','ecbe7b',[(.128,.025,.025),(.124,.046,.046),(.094,.073,.073),
                               (.044,.084,.084),(.033,.079,.079)],24)
    # Articulated LED desk light instead of the hotel banker's shade.
    with at((-4.79,1.371,6.214)):
        rod('Grey',DEEP,O,(0,.025,0),.133,20,True)
        rod('Steel',ALLOY,(0,.024,0),(0,.042,0),.101,18,True)
        for a,b in [((0,.047,0),(-.105,.275,-.036)),((-.105,.275,-.036),(.033,.451,0))]:
            for s in BOTH:
                rod('Steel',WHITE,V(a)+X*.019*s,V(b)+X*.019*s,.009,7)
            rod('Grey',DEEP,V(b)-Z*.022,V(b)+Z*.021,.032,12,True)
        with at((.035,.46,0),(.21,.18,-.056)):
            press('Steel',WHITE,O,(.423,.063,.084),.026)
            box('Rubber',COAL,(0,-.031,0),(.391,.024,.079))
            box('Lamp','fff5dc',(0,-.046,0),(.348,.012,.069))
        cable('Rubber',INK,[(.03,.472,.012),(-.148,.266,.022),(-.06,.04,-.034),
                            (-.08,.005,-.141),(-.13,.003,-.571),(-.139,-.067,-.827)],.005,6)
    # Numbered hooks and sealed key envelopes on a steel peg board.
    with at((-4.302,1.566,2.149)):
        press('Grey',BAND,O,(2.757,1.351,.11),.049)
        press('Steel',ALLOY,(0,0,.061),(2.653,1.238,.046),.027)
        for j in range(3):
            for i in range(9):
                x=(i-4)*.282
                y=.361-j*.363
                box('Paper',IVORY,(x,y+.09,.087),(.221,.067,.01))
                box('Grey',DEEP,(x,y+.089,.093),(.086 if i%2 else .107,.018,.005))
                rod('Steel',INK,(x,y,.08),(x,y,.162),.008,6)
                if (i+5*j)%7 in [1,3]: continue
                ring('Steel',WHITE,(x,y-.034,.132),.04,.006,12,5)
                with at((x,y-.126,.146),(0,0,rand(-.29,.31))):
                    box('Steel','e3af4d' if i%4 else RED,O,(.11,.128,.021))
                    box('Paper',WHITE,(0,.005,.013),(.073,.051,.006))
                    for k in [-.021,.023]:
                        rod('Steel',ALLOY,(k,-.052,0),(k,-.149,0),.013,6)
                    box('Grey',DEEP,(.034,-.135,0),(.033,.046,.019))
        box('Steel',DEEP,(.181,.79,-.011),(2.201,.355,.067))
    with at((-5.586,1.406,2.157)):
        for i in range(2):
            rod('Steel',WHITE,(-.22,.49,i*.055),(-.22,-.477,i*.055),.014,7)
    # Original sheets, ruler jack and a plugged-in desk radio.
    with at((-4.474,.848,2.511)):
        press('Grey',DEEP,(.96,.173,.012),(.446,.346,.337),.048)
        grille((.983,.111,.191),.303,.107,5)
        box('Dial','da692f',(.953,.253,.186),(.224,.054,.009))
        for x in [.796,1.117]:
            rod('Steel',WHITE,(x,.24,.183),(x,.24,.216),.034,9,True)
        rod('Steel',ALLOY,(1.048,.318,-.068),(1.155,.791,-.068),.008,6)
        ticket((.252,.001,.002),.244,"record")


def roll():
    # One 1 m by 1 m assembly. Its parent reels it into the overhead
    # cassette. No Z-fighting with the glass or new physical wall.
    box('Grey','c8cbc9',(0,-.5,0),(1.,.997,.018))
    for j in range(14):
        y=-(j+.5)/14
        box('Grey','747985',(0,y,.012),(1.,.012,.014))
        box('Steel',WHITE,(0,y+.009,.019),(1.,.007,.014))
    box('Grey',DEEP,(0,-.978,.017),(1.,.044,.033))
    box('Oil',YELLOW,(0,-.963,.036),(1.,.008,.009))


def line_board():
    # Mounted on the visitor's left, not in front of the egress track.
    for s in BOTH:
        rod('Steel',ALLOY,(.925*s,0,0),(.925*s,.447,0),.019,8)
    press('Grey',DEEP,(0,0,0),(2.616,.488,.122),.036)
    legend('line',(0,.011,.067),2.462)
    with at(rot=(0,pi,0)):
        legend('return',(0,.011,.067),2.462)
    box('Lamp','fffee9',(0,-.246,0),(1.864,.017,.056))


def issuer():
    box('Steel',DEEP,(0,.037,0),(.676,.071,.552))
    press('Grey',BONE,(0,.724,0),(.567,1.369,.48),.053)
    box('Grey',BLUE,(0,.591,.237),(.495,.844,.042))
    grille((0,.394,.269),.384,.286,12)
    box('Rubber',INK,(0,.788,.262),(.367,.052,.011))
    press('Steel',WHITE,(0,.806,.286),(.359,.016,.058),.004)
    grid('Paper',IVORY,(2,9),lambda u,v:((u-.5)*.118,.775-.174*v,.285+.115*v-.053*v*v))
    with at((0,1.245,.19),(-.343,0,0)):
        press('Grey',DEEP,O,(.562,.483,.137),.058)
        press('Steel',ALLOY,(0,0,.064),(.504,.416,.023),.04)
        press('Rubber',BLACK,(0,.049,.077),(.462,.263,.013),.032)
        sign('seal',(0,.049,.092),.424,False)
        for x in [-.114,.114]:
            press('Dial','ffc343' if x>0 else '82a9f9',(x,-.133,.079),(.154,.055,.024),.019)
    # Acrylic information panel and two paper forms face the queue.
    press('Grey',DEEP,(0,1.654,-.194),(.541,.53,.054),.031)
    legend("record",(0,1.669,-.156),.334)
    box('Grey',DEEP,(0,1.443,-.168),(.56,.029,.093))


def window():
    # 3440 mm reveal. Normal local +Z looks back towards the film reader.
    for i in BOTH:
        box('Steel',ALLOY,(i*1.685,1.592,0),(.104,3.192,.238))
        box('Rubber',INK,(i*1.611,1.662,-.014),(.044,1.882,.117))
        box('Grey',BONE,(i*1.607,1.641,.091),(.059,1.756,.073))
    box('Grey','d7c7ad',(0,.435,0),(3.442,.87,.165))
    box('Steel',DEEP,(0,.051,0),(3.448,.112,.191))
    box('Grey',FAWN,(0,.88,.093),(3.473,.079,.411))
    box('Steel',WHITE,(0,.872,.307),(3.451,.027,.01))
    box('Grey','e2d6c3',(0,2.927,0),(3.466,.538,.188))
    box('Grey',DEEP,(0,2.658,.051),(3.415,.177,.214))
    box('Steel',ALLOY,(0,2.558,.059),(3.233,.041,.156))
    for s in BOTH:
        panel('Glass',PANE,(s*.803,1.739,-.041),(1.612,1.708))
        for y in [1.07,1.114,2.366]:
            panel('Paper',BONE,(s*.8,y,-.03),(1.616,.015))
        for i in range(8):
            box('Steel',DEEP,(s*1.29,2.86+i*.028,.097),(.523,.014,.021))
    box('Steel',ALLOY,(0,1.747,-.052),(.054,1.646,.074))
    legend('compare',(0,2.935,.129),2.01)
    grille((0,.431,.098),1.44,.433,9)
    for s in BOTH:
        legend("file",(s*1.196,.435,.103),.551)
    with at((1.036,.931,.17),(0,.13,0)):ticket(O,.157)


def index():
    # Map cabinet: fitted flush to a continuous dark recess. Four moving
    # drawers are instantiated separately inside this carcass.
    box('Grey',DEEP,(0,.667,-.315),(2.46,1.236,.622))
    box('Rubber',INK,(0,.053,-.325),(2.39,.106,.57))
    for i in range(4):
        x=(i-1.5)*.597
        for j in [0,1,2,3]:
            with at((x,.258+.291*j,.032)):
                if i==3-j:continue
                press('Grey','c2b397',O,(.574,.269,.06),.016)
                pull((0,-.046,.028),.127)
                legend('file',(0,.063,.073),.172,.008)
    for j in range(5):
        box('Steel',WHITE,((j-2)*.597,.681,.019),(.017,1.181,.078))
    box('Grey','865735',(0,1.316,-.22),(2.556,.068,.947))
    legend("records",(0,1.313,.263),.387,.004)
    for i in range(7):
        ticket((.346+rand(-.039,.047),1.353+i*.003,-.065+rand(-.04,.057)),.254)
    for s in BOTH:
        for j in range(3):
            press('Grey',FAWN if j!=1 else LACQUER,(s*.918,1.407+j*.111,-.091),(.397,.104,.563),.015)
            box('Paper',IVORY,(s*.918,1.41+j*.111,.197),(.254,.058,.007))


def drawer():
    press('Grey','d9ceb7',O,(.574,.269,.06),.016)
    pull((0,-.046,.028),.133)
    legend('file',(0,.063,.073),.172,.008)
    box('Steel',DEEP,(0,-.119,-.295),(.545,.016,.552))
    for s in BOTH:
        box('Steel',ALLOY,(s*.261,-.07,-.293),(.013,.096,.516))
    for i in range(13):
        box('Paper',pick([BONE,FAWN,'cc9161']),(0,-.063+i*.006,-.256),(.411,.009,.322))
    with at((0,.023,-.298),(0,.053,0)):
        ticket(O,.296)


def table():
    # Cabinet for the emulsion dryer and individual paper negatives.
    box('Steel',DEEP,(0,.402,-.308),(1.601,.803,.608))
    for i in [-.407,.407]:
        press('Grey',FAWN,(i,.423,.015),(.776,.673,.043),.029)
        pull((i,.656,.044))
    box('Grey',LACQUER,(0,.84,-.194),(1.734,.077,.842))
    box('Rubber',INK,(0,.892,-.167),(1.448,.027,.581))
    paving('Lamp','fff3dc',(0,.909,-.167),(1.369,.527))
    for j in range(5):
        x=-.532+j*.266
        for s in BOTH:
            box('Steel',ALLOY,(x,.927,-.167+.204*s),(.288,.024,.056))
        paving('Oil','673b25',(x,.919,-.167),(.175,.416))
        for n in range(3):
            paving('Rubber','281d16',(x,.922,-.303+n*.135),(.144,.099))
    for s in BOTH:
        rod('Steel',ALLOY,(s*.771,.881,-.511),(s*.771,2.36,-.511),.034,9)
        rod('Steel',DEEP,(s*.771,2.24,-.511),(s*.771,2.313,-.094),.021,8)
    strip((0,2.239,-.132),1.458,True,'ffdcc3')
    legend("records",(0,2.441,-.351),1.697)
    for i in range(2):
        rod('Steel',ALLOY,(-.77,1.643+i*.49,-.507),(.77,1.643+i*.49,-.507),.013,8)
        for j in range(6):
            with at((j*.251-.632,1.65+i*.49,-.45),(0,rand(-.23,.19),rand(-.11,.11))):
                box('Oil',BLACK,(0,-.184,0),(.174,.374,.006))
                box('Steel',WHITE,(.02,.001,0),(.038,.062,.146))
                for n in range(3):
                    panel('Paper','f6c683',(0,-.07-n*.112,.007),(.143,.098))
                    panel('Paper',pick(['674338','432121','8e5b33']),(0,-.09-n*.112,.01),(.08,.049))
                    lens('Paper','422a21',(0,-.051-n*.112,.011),.047,.051,.022,2)


MODELS={'check_clerk':clerk, 'check_roll':roll, 'check_board':line_board, 'check_issuer':issuer,
        'check_window':window, 'check_index':index, 'check_drawer':drawer, 'check_dryer':table}
