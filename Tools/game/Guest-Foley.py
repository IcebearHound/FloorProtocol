"""Foley for 多一位. Python 3.14 + NumPy 2, same renderer as Breathe-Foley.py.
Use a new scratch folder and pass it as --foley=... to dev/bake_guest_foley.gd.
The source uses pressure pulses, noise and air cavities, no samples or music.
"""
import argparse
import runpy
from pathlib import Path

import numpy as np

base = runpy.run_path(str(Path(__file__).with_name("Breathe-Foley.py")))
clock, pulse, envelope, clack, pipe, flutter, air, larynx, save = (
    base[k] for k in "clock pulse envelope clack pipe flutter air larynx save".split()
)


def carton(folder):
    # Two small impacts, enough silence to hear a response, then a last
    # knock. The three contacts recur in other guises all the way to the train.
    t = clock(1.62)
    y = .23 * air(t, 127, 68) * pulse(t, .009, .12, .37)
    for at, f, hit in [(.04, 117, .69), (.23, 163, .57), (.94, 87, 1.)]:
        body = air(t, 155, 72) + .37 * air(t, 470, 162)
        y += hit * (body * pulse(t, at, .0017, .071) + clack(t, at, f, .083))
        y += .34 * hit * clack(t, at+.008, f*8, .014)
        y += .17 * hit * air(t, 2120, 1910) * pulse(t, at+.017, .003, .07)
    y += .42 * larynx(t, 60+23*t, .18, [(288, 86, .62), (721, 260, .24)]) * pulse(t, 1.05, .057, .157)
    save(folder, "inside", y, .34)

    t = clock(1.83)
    # Adhesive free, serrations passing under tension; breath under the flap.
    y = .42 * air(t, 130, 87) * pulse(t, .0, .06, .26)
    for i in range(29):
        at = .061 + i*.012 + np.sin(i*4.3)*.009 + i*i*.00014
        y += .57 * clack(t, at, 1120+592*np.sin(i**2), .013)
        y += .29 * air(t, 2100, 1500) * pulse(t, at, .0005, .013)
    y += (clack(t, .49, 119, .089) + .7 * clack(t, .514, 547, .029))
    pitch = envelope(t, (0, 55), (.44, 47), (.907, 130), (1.14, 73), (1.812, 39))
    y += larynx(t, pitch, .059, [(223, 129, .62), (893, 173, .32), (1740, 376, .21)]) * pulse(t, .324, .166, .35)
    y += .45 * air(t, 1330, 660) * (flutter(t, 73, .61)+.62) * pulse(t, .91, .063, .13)
    save(folder, "peel", y, .53)


def corridor(folder):
    # A failing telephone bell stretched beyond the brass plate, then the
    # clicking of a line picked up further and further down the hall.
    t = clock(3.02)
    y = .53 * air(t, 102, 38) * pulse(t, 0, .11, .46)
    for i in range(7):
        d = .037 + i*.055
        y += .27 * (clack(t, d, 1274+11*i, .071)+.45*clack(t, d, 2388-28*i, .087))
    scrape = pipe(t, 281+51*flutter(t, 24, .28)-t*66)
    y += (scrape+.49*air(t, 568, 80))*pulse(t, .293, .164, .46)
    for i in range(5):
        at = .561 + .181*i+.023*i*i
        y += ((.67**i) * clack(t, at, 324-i*23, .076) +
              air(t, 173, 78)*pulse(t, at, .011, .163)*.82**i)
    y += .47 * larynx(t, 48+19*t, .26, [(275, 116, .65), (1113, 319, .52)]) * pulse(t, 1.09, .42, .297)
    save(folder, "extension", y, 1.29)

    t = clock(1.34)
    y = clack(t, .024, 212, .082) + clack(t, .07, 600)
    y += air(t, 73, 28) * pulse(t, .063, .01, .22)
    y += .38*clack(t, .19, 1533, .047) + .57*clack(t, .199, 275, .079)
    y += air(t, 1235, 780)*pulse(t, .137, .089, .098)*.71
    y += larynx(t, 41+104*t, .068, [(130, 82, .92), (711, 120, .41), (1688, 178, .26)]) * pulse(t, .13, .091, .18)
    save(folder, "jamb", y, 1.13)


def fuel(folder):
    t = clock(3.63)
    # Wet belts slip; a row of engines starts overhead in reverse order.
    y = air(t, 65, 26)*pulse(t, .11, .061, .753)
    for i in range(3):
        at = .17 + .29*i
        rev = np.clip((t-at)*.86, 0, 1)
        pressure = 29.7+4*i+49*rev**2 + flutter(t, 39, 1.67)
        wheel = pipe(t, pressure)
        noise = air(t, 147+i*35, 105) + .31*air(t, 794, 260)
        body = .43*pipe(t, pressure*2.) + .26*pipe(t, pressure*3.97)
        y += ((wheel*.43+.72)**3*noise+body)*pulse(t, at, .149, .937)
        y += .92*clack(t, at+.021, 176+i*35, .078)
    y += air(t, 1261, 411)*flutter(t, 48, .38)*pulse(t, 1.97, .37, .43)
    save(folder, "axle", y, 1.03)

    t = clock(3.9)
    y = .52 * air(t, 82, 54)*pulse(t, .029, .23, .86)
    for at in [.031, .24, .966]:
        pitch = 394 - np.clip(t-at, 0, 1)*48+flutter(t, 17, 4)
        # A jammed car horn and a lower throat in the same resonator.
        horn = pipe(t, pitch)+.54*pipe(t, pitch*2.07)+.43*pipe(t, pitch*3.14)
        y += .44 * horn*pulse(t, at, .026, .44 if at>.5 else .073)
        y += .67 * clack(t, at, 125, .064)
    y += larynx(t, 59+22*np.sin(t*3.1), .084, [(155, 91, .74), (829, 129, .35)]) * pulse(t, .76, .23, .87)
    y += base["flow"](t, 88)[::-1]*pulse(t, .653, .5, 1.41)*.77
    save(folder, "convoy", y, 1.47)


def shoulders(folder):
    t = clock(2.87)
    throat = larynx(t, 53+36*np.sin(t*1.33)**2, .166,
                    [(143, 61, .81), (550, 127, .56), (1165, 241, .39), (2825, 532, .17)])
    y = throat * envelope(t, (0, .0), (.32, .28), (.72, .73), (.89, .06), (1.11, .13), (1.9, .49), (2.74, .0))
    y += .86*air(t, 1091, 556)*pulse(t, .4, .08, .19)
    for at in [.04, .34, .86, 2.01, 2.09]:
        y += clack(t, at, 236, .031) + .58*clack(t, at+.028, 1722, .022)
    save(folder, "collar", y, .2)

    t = clock(2.68)
    pitch = envelope(t, (0., 196), (.113, 89), (.472, 49), (.71, 118), (1.17, 53), (2.4, 32))
    y = larynx(t, pitch, .054, [(197, 93, .65), (875, 163, .81), (1178, 71, .33)]) * pulse(t, .0, .048, .263)
    y += air(t, 89, 61)*pulse(t, .602, .012, .347)
    y += base["flow"](t, 163)*pulse(t, .685, .033, .22)
    for i in range(11):
        y += clack(t, .679+.007*i*i, 317+150*np.cos(i), .039)*.91**i
    save(folder, "fall", y, 1.08)

    t = clock(.88)
    y = air(t, 480, 272)*pulse(t, 0, .038, .054)
    for at in [.011, .426]:
        y += .69*clack(t, at, 108, .079)+.37*clack(t, at+.065, 659)
        y += (air(t, 92, 43)+.76*base["flow"](t, 57))*pulse(t, at, .015, .085)
    save(folder, "trail", y, .79)

    t = clock(1.45)
    y = air(t, 177, 69)*pulse(t, .12, .073, .17)
    y += air(t, 2033, 965)*pulse(t, .014, .027, .069)
    for i in range(11):
        y += clack(t, .04+.028*i, 892-i*48, .02)
    y += larynx(t, 98-t*24, .12, [(187, 79, .72), (918, 136, .62)])[::-1]*pulse(t, .057, .21, .23)
    save(folder, "shutter", y, 1.12)

    t = clock(.726)
    y = air(t, 332, 127)*pulse(t, .0, .032, .12)
    for i in range(16):
        at = .132+i*.009
        y += .54*clack(t, at, 718+403*np.cos(13.7*i), .011)
        y += .41*air(t, 1482, 912)*pulse(t, at, .001, .013)
    y += base["flow"](t, 63)*pulse(t, .126, .045, .114)+clack(t, .207, 128)
    save(folder, "crust", y, .37)

    t = clock(1.38)
    power = envelope(t, (0, 73), (.21, 123), (.73, 124), (.93, 61), (1.18, 0))
    y = (.27*pipe(t, power*2.1)+air(t, 371, 172)) * pulse(t, .082, .036, .42)
    for i in range(24):
        y += .41*clack(t, .119+i*.03, 691+39*np.sin(i*6.87), .016)
    y += air(t, 1284, 566)*pulse(t, .823, .017, .106)
    save(folder, "bill", y, .51)


def domestic(folder):
    # A voice in sealed glass, a fingernail losing traction.
    t = clock(3.79)
    h = envelope(t, (0, 40), (.19, 61), (.64, 39), (.91, 54), (1.72, 80), (2.88, 42))
    voice = larynx(t, h, .089, [(105, 71, .7), (303, 61, .81), (1090, 369, .21)])
    y = voice*(pulse(t, .32, .17, .23)+.8*pulse(t, 1.01, .36, .51))
    y += .61*air(t, 612, 320)*pulse(t, .16, .21, .53)
    for i, at in enumerate((.06, .225, 1.01)):
        y += .51*clack(t, at, 170-i*11, .057)+.36*clack(t, at+.002, 723, .048)
    squeak = pipe(t, 492+127*np.sin(t*4.06)+flutter(t, 96, 39))
    y += (squeak+.36*air(t, 921, 412))*pulse(t, 1.88, .11, .27)
    save(folder, "glass", y, .98)

    t = clock(2.44)
    y = .61*air(t, 119, 72)*pulse(t, 0, .04, .32)
    for i in range(6):
        at = .256+.193*i+.014*i*i
        y += clack(t, at, 1388-68*i, .014)+.62*clack(t, at+.023, 136+i, .061)
        y += (air(t, 1358, 740)+.46*air(t, 195, 166))*pulse(t, at+.03, .006, .05)
    y += larynx(t, 141-41*t,.068,[(204,77,.69),(623,201,.43)])*pulse(t, 1.07, .16, .23)
    save(folder, "thread", y, 1.29)

    # Water falls back to the ceiling. A metal bedstead wrenches free.
    t = clock(3.21)
    y = base["flow"](t, 67)[::-1]*pulse(t, 0, .28, .86)
    for i in range(5):
        at = .47+i*.142
        y += .72*clack(t, at, 90+i*6, .093)+.34*clack(t, at+.006, 242+i*7, .044)
    rusty = pipe(t, 118+67*np.sin(t*2.9)+flutter(t, 44, 8))
    y += rusty*(.52+.32*air(t, 571, 337))*pulse(t,.729,.251,.37)
    y += air(t, 75, 33)*pulse(t, 1.39,.039,.245)
    save(folder, "bed", y, 1.02)

    t = clock(2.26)
    y = .24*air(t, 81, 32)*pulse(t, .05, .032, .65)
    for i, at in enumerate((.03, .44, .571, 1.26)):
        y += .23*air(t, 1462, 1090)*pulse(t, at, .069, .18)
        y += .47*air(t, 430, 121)*pulse(t, at+.031, .089, .245)
        y += .39*clack(t, at+.24, 83+12*i, .079)
    y += larynx(t, 45+14*t,.117,[(299,112,.32),(489,139,.29),(862,341,.14)])*pulse(t,.71,.217,.31)
    save(folder, "sheet", y, 1.03)

    t = clock(3.83)
    y = clack(t, .07, 501, .022)+.62*clack(t, .104, 1399, .039)
    # A spiral uncoils. The answering end coughs right into its diaphragm.
    wire = pipe(t, 648+135*t+flutter(t,71,13))
    y += (wire+.39*air(t, 819, 315))*pulse(t, .29,.16,.23)
    for i in range(15):
        y += .48*clack(t, .44+.09*i-.0021*i*i, 526-21*i, .023)
    y += .53*air(t, 1700, 710)*pulse(t, 1.31, .036,.23)
    y += .64*clack(t, 1.34, 188, .035)
    y += larynx(t, 107-19*t,.128,[(313,48,.65),(823,73,.47),(980,170,.29)])*pulse(t, 1.76, .17, .347)
    save(folder, "wake", y, 1.36)

    t = clock(1.046)
    h = 253+57*np.sin(t*19)+flutter(t, 71, 28)
    y = (air(t, 429, 133)+pipe(t,h))*pulse(t,.026,.041,.098)
    for i in range(6):
        y += .74*clack(t, .06+i*.042, 642+136*i, .023)
    y += air(t, 90, 47)*pulse(t,.278,.023,.134)
    save(folder, "coil", y, .71)

    t = clock(2.64)
    y = .45*air(t,114,80)*pulse(t,.018,.088,.56)
    for i, at in enumerate((.078,.27,.93)):
        y += .67*clack(t,at,249-i*28,.025+i*.024)
        y += (pipe(t,132+flutter(t,61,14))+.26*air(t,639,382))*pulse(t,at,.008,.03 if i<2 else .22)
    y += larynx(t,51+32*t,.19,[(444,94,.51),(1218,230,.3)])*pulse(t,1.47,.16,.148)
    save(folder, "listen", y, .59)


def witnesses(folder):
    # A pen riding across coarse paper. The cap is also an ink stamp.
    t = clock(1.76)
    y = .43*clack(t, .012, 410)+.38*clack(t, .033, 948)
    grain = air(t, 1414, 931)+.51*air(t, 3213, 1968)
    for i, at in enumerate((.023,.127,.192,.274,.429,.51,.652,.726,1.12)):
        y += grain*(.67+.19*np.sin(81*t)+flutter(t, 64, .12))*pulse(t, at, .002,.045)
        y += .53*clack(t,at,490+237*np.sin(i*1.34),.013)
    y += .43*air(t, 82, 49)*pulse(t, .52, .17, .27)
    save(folder, "pen", y, 1.06)

    t = clock(1.73)
    y = .49*air(t,716,340)*pulse(t,0,.053,.069)
    y += 1.26*clack(t,.17,95,.127)+clack(t,.179,512,.029)+.55*clack(t,.206,223,.083)
    y += .48*air(t,2210,1752)*pulse(t,.38,.015,.059)
    y += larynx(t,114-53*t,.182,[(122,76,.79),(487,124,.41),(1444,731,.23)])*pulse(t,.21,.074,.26)
    save(folder, "stamp", y, 1.1)

    # A safety line pulled out through a rusty eye, a heavy oilskin drying.
    t = clock(2.471)
    y = .49*air(t,139,57)*pulse(t,.0,.017,.21)+.51*air(t,312,135)*pulse(t,.21,.11,.45)
    for i in range(31):
        at = .027+i*.014+.00068*i*i
        y += .44*clack(t,at,1173-19*i,.017)
    y += .66*clack(t,1.096,66,.095)+.49*clack(t,1.13,409,.047)
    y += .44*pipe(t,93+48*np.sin(t*2.5)+flutter(t,66,12))*pulse(t,.81,.12,.36)
    y += .41*base["flow"](t,48)*pulse(t,.98,.11,.51)
    save(folder, "rescue", y, .89)

    t = clock(3.31)
    y = .49*larynx(t, 87-19*t,.23,[(275,77,.67),(714,246,.52)])*pulse(t,.017,.083,.29)
    y += .54*air(t, 1270, 802)*pulse(t,.18,.144,.32)
    y += base["flow"](t,99)*pulse(t,.34,.063,.43)
    y += .54*clack(t,.65,113,.094)+.58*clack(t,.74,87,.16)
    for j in range(5):
        at = .83+j*.187
        y += .35*clack(t, at, 1267+j*47,.014)+.51*clack(t,at+.014,383,.035)
    save(folder, "shed", y, .92)


def moult(folder):
    # Bunched conductors scrabble on the concrete, paired relays close.
    t = clock(2.11)
    y = air(t, 160, 84)*pulse(t,.271,.19,.27)*.68
    for j in range(4):
        for k in range(7):
            at=.03+.011*j*j+.38*j+.021*k+.002*np.sin(k*j)
            y+=.45*clack(t,at,729+126*k, .012)*(.53+.38*np.sin(2*k))
            y+=.39*air(t, 2260, 1748)*pulse(t, at, .0006, .012)
            y+=.31*clack(t,at+.006,176+17*j,.024)
    y+=.42*air(t, 777, 389)*flutter(t, 89, .6)*pulse(t,1.07,.09,.17)
    save(folder, "wire", y, .44)

    t = clock(1.86)
    y = air(t, 115, 93)*pulse(t,.06,.07,.18)
    y += larynx(t,156-98*t.clip(0,1),.16,[(574,162,.45),(928,321,.51),(1980,690,.26)])*pulse(t,.13,.067,.26)
    for at in [.043,.211,.899]:
        y+=clack(t,at,413,.046)+.43*clack(t,at+.011,724,.017)
        y+=air(t, 1728, 1241)*pulse(t,at,.001,.063)
    y += .91*base["flow"](t, 143)*pulse(t,.29,.03,.24)
    save(folder, "molt", y, .64)


def weight(folder):
    # Enamel ribs unseat, one after the other. Air in the manifold
    # escapes more slowly than the person lets go of the handle.
    t=clock(2.71)
    rush = air(t,219,111)+.6*air(t,430,246)+.3*air(t,1639,915)
    y=rush*pulse(t,.12,.32,.58)*(.76+flutter(t,94,.36))
    for j in range(7):
        at = .037+j*.103+j*j*.019
        y+=clack(t,at,162+17*np.sin(j),.11)+.43*clack(t,at+.019,689,.04)
        y+=.43*clack(t,at+.033,94,.067)
    f=envelope(t,(0,52),(.74,83),(1.3,55),(2.72,41))
    y+=larynx(t,f,.13,[(147,59,.82),(513,149,.57)])*pulse(t,.41,.32,.51)
    save(folder, "bellows", y, 1.23)
    t=clock(1.73)
    y=(pipe(t,174+8*np.sin(9*t))+air(t, 310, 161))*pulse(t,.016,.23,.37)
    for k in range(21):
        at=.024+k*.051+.015*np.sin(k)
        y+=.8*clack(t,at,405,.023)+.7*clack(t,at+.008,143,.063)
        y+=.6*air(t,1350,812)*pulse(t,at,.002,.024)
    y+=.37*air(t,961,381)*pulse(t,.85,.044,.18)
    y+=1.22*clack(t,1.17,133,.169)
    save(folder, "ratchet", y, .83)


def terminal(folder):
    t=clock(4.37)
    # Axle motion muffled by a shallow flood, opposite wheel sets
    # answering on the other side. The tunnel is part of the sound.
    wet=base["flow"](t, 137)*.36
    y=air(t,84,39)*(.76+.35*np.sin(13*t))+air(t,174,80)*.57+wet
    for i in range(10):
        for offset in [.0,.08]:
            at=.1+i*.386+offset
            y+=clack(t,at,205,.059)*1.34+clack(t,at+.04,76,.106)
            y+=air(t,384,187)*pulse(t,at,.008,.114)
    y*=np.clip(t*6.,0,1)*np.clip((4.31-t)*2.6,0,1)
    save(folder, "commute", y, 1.44)
    t=clock(2.19)
    # Braking shoes slip on a wet guideway.
    heat = 567-125*t+16*np.sin(10*t)+14*flutter(t,27,.71)
    y=(.4*pipe(t,heat)+.11*pipe(t,heat*2.14)+.61*air(t,530,185))*pulse(t,.01,.33,.31)
    y+=(air(t,103,87)+.55*base["flow"](t,83))*pulse(t,.011,.09,.59)
    for at in [.84,1.13,1.81]:
        y+=clack(t,at,114,.113)+.71*clack(t,at+.029,761,.039)
    save(folder, "station", y, .91)
    t=clock(2.75)
    y=air(t,1044,786)*pulse(t,.02,.024,.145)
    y+=(.71*clack(t,.12,61,.22)+clack(t,.47,111,.083))
    y+=air(t,257,130)*flutter(t,62,.63)*pulse(t,.11,.075,.223)
    for i in range(4):
        at=.6+.091*i
        y+=larynx(t,93+14*i+23*np.sin(t*6.), .145,[(232,54,.48),(957,186,.34),(1242,293,.23)])*pulse(t,at,.16,.37)
        y+=.3*air(t, 1402,841)*pulse(t,at+.35,.13,.27)
    save(folder, "release", y, 1.09)
    t=clock(3.29)
    y=air(t,234,162)*pulse(t,.07,.023,.6)
    for i in range(51):
        at=.071+.034*i+.025*np.sin(3*i)
        y+=.41*air(t,1304+i*14,734)*pulse(t,at,.002,.046)*(.46+.44*np.cos(i*.431))
        y+=.28*clack(t,at+.013,170+42*np.cos(i*.64),.064)
    pitch = envelope(t,(0,66),(.56,80),(1.32,123),(1.97,51),(3.3,39))
    y+=larynx(t,pitch,.065,[(137,56,.8),(773,123,.32),(1768,485,.18)])*pulse(t,.913,.13,.44)
    y+=clack(t,1.31,92,.167)+clack(t,1.48,87,.112)
    save(folder, "freight", y, 1.29)
    t=clock(2.21)
    y=.4*air(t,217,84)*pulse(t,.05,.018,.26)
    for i in range(31):
        at=.072+.014*i+i*i*.00011
        y+=.31*clack(t,at,523+i*16,.008)+.32*air(t,2204,772)*pulse(t,at,.001,.013)
    for at in [.831,1.06,1.77]:
        y+=.75*clack(t,at,131,.083)+.49*clack(t,at+.011,986,.021)
    y+=air(t,2154,1487)*pulse(t,.45,.089,.163)*.72
    save(folder, "stub", y, .53)


def scale_room(folder):
    # A drawing opens into a little room. Wooden pins popping under the
    # card; three very small soles; one latch too big for the model.
    t = clock(1.83)
    y = .24 * air(t, 226, 101) * pulse(t, .064, .083, .28)
    for n in range(4):
        at = .01 + n*.184 + n*n*.013
        rustle = air(t, 1790+n*356, 1231) * (.68 + flutter(t, 52, .8))
        y += (.33 + n*.09) * rustle * pulse(t, at, .017, .062+n*.014)
        for j in range(10):
            jolt = at + .059 + j*.017 + .006*np.sin(n-j*3.1)
            y += .31*clack(t, jolt, 2154+521*np.cos(j+n), .008)
        y += .75*clack(t, at+.131, 503-n*44, .036)
    y += clack(t, 1.021, 121, .14) + .39*air(t, 271, 97)*pulse(t, 1.07, .017, .079)
    save(folder, "fold", y, .66)

    t = clock(.49)
    y = .54*clack(t, .014, 1783, .031)+.74*clack(t, .026, 831, .023)
    y += .11*air(t, 836, 671)*pulse(t, .03, .013, .042)
    y += .52*clack(t, .106, 967, .04)+.32*clack(t, .122, 319, .029)
    save(folder, "patter", y, .16)

    t = clock(3.17)
    y = .61*clack(t, .05, 671, .021)+.49*clack(t, .067, 2802, .018)
    y += .38*clack(t, .247, 401, .042)+.32*clack(t, .284, 1413, .013)
    y += .45*pipe(t, 350+flutter(t, 67, 14.)+t*373)*pulse(t, .268, .146, .092)
    y += .51*air(t, 210, 85)*pulse(t, .53, .21, .28)
    pitch = envelope(t, (0, 117), (.58, 154), (.92, 61), (1.09, 26), (1.53, 46), (2.62, 30))
    y += larynx(t, pitch, .181, [(181, 64, .77), (740, 123, .69), (1583, 327, .36)])*pulse(t, .54, .19, .33)
    y += 1.1*clack(t, 2.184, 82, .17)+clack(t, 2.203, 336, .057)
    y += air(t, 123, 76)*pulse(t, 2.171, .012, .117)
    save(folder, "latch", y, 1.32)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    args.folder.mkdir(parents=True, exist_ok=False)
    carton(args.folder)
    corridor(args.folder)
    fuel(args.folder)
    shoulders(args.folder)
    domestic(args.folder)
    witnesses(args.folder)
    moult(args.folder)
    weight(args.folder)
    terminal(args.folder)
    scale_room(args.folder)
