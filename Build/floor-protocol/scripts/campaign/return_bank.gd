extends "res://scripts/campaign/casting_surface.gd"
## A freestanding porcelain-backed service bank. Front-view coordinates
## (operator right / up / towards operator) are turned once at the bench.
const OLD=Color("8d9587")
const GRAPHITE=Color("586363")
const OXIDE=Color("884235")
const LACQUER=Color("263134")
const STRAW=Color("ffc769")
const PAPER=Color("edd8ab")

func station():
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	workbench()
	cabinet()
	tray()
	power()
	gauge()
	tuner()

func workbench():
	# The former worktop left a void behind the dial and no load path
	# for the lip of the vise. Keep the same solid footprint.
	for x in [-.752,.752]:
		for z in [-.261,.261]:
			soft(Vector3(x,.386,z),Vector3(.068,.752,.066),.009,OLD,IRON)
			soft(Vector3(x,.018,z),Vector3(.10,.036,.105),.011,LIGHT,RUBBER)
			soft(Vector3(x,.070,z),Vector3(.073,.051,.074),.01,SHADE,ZINC)
		soft(Vector3(x,.19,0),Vector3(.06,.073,.56),.018,SHADE,IRON)
		for y in [.19,.61,.692]: stud(Vector3(x,y,.294),1.15)
	casting(Vector3(0,.19,-.25),Vector3(1.46,.076,.056),.013,IRON)
	casting(Vector3(0,.707,.245),Vector3(1.48,.09,.062),.014,IRON,OLD)
	for j in 4:
		soft(Vector3(0,.791,-.243+.162*j),Vector3(1.65,.058,.162),.008,Color("e7d3be"),WOOD,Basis.IDENTITY,.002)
	for x in [-.779,.779]:
		soft(Vector3(x,.75,0),Vector3(.068,.036,.617),.01,SHADE,ZINC)
		casting(Vector3(x,.79,.32),Vector3(.068,.062,.009),.011,ZINC)
		stud(Vector3(x,.79,.324),.66)
	rod(Vector3(-.78,.674,.248),Vector3(.78,.674,.248),.029,Color.WHITE,RUBBER,16)

func cabinet():
	# Skirt and bus-bar covers. Flanged uprights continue to the top
	# instead of burying disconnected gauges in the brickwork.
	casting(Vector3(0,.87,.018),Vector3(1.639,.096,.46),.021,IRON)
	casting(Vector3(0,1.269,-.087),Vector3(1.627,.868,.149),.042,JADE)
	casting(Vector3(0,1.307,-.007),Vector3(1.577,.752,.042),.03,RUBBER)
	casting(Vector3(0,1.309,.005),Vector3(1.546,.718,.045),.025,IRON,OLD)
	casting(Vector3(0,1.685,-.009),Vector3(1.674,.054,.353),.025,IRON)
	casting(Vector3(0,1.654,.138),Vector3(1.53,.017,.037),.007,ZINC)
	for x in [-.789,.789]:
		casting(Vector3(x,1.24,.016),Vector3(.046,.832,.337),.01,IRON)
		for y in [1.476,1.614]:
			stud(Vector3(x,y,.183),.91)
	for n in 11:
		casting(Vector3(-.499+n*.067,1.596,.037),Vector3(.046,.012,.03),.006,RUBBER)
	for i in 6:
		var x=.02+.142*i
		var back=Vector3(x,1.479,.029)
		turn(back,[Vector2(.036,0),Vector2(.037,.019),Vector2(.026,.023),Vector2(.021,.043),Vector2(.034,.05),Vector2(.033,.062),Vector2(.023,.068),Vector2(.018,.082),Vector2(0,.082)],IVORY,GLAZE,16,FACE)
		rod(back+Vector3.BACK*.082,back+Vector3.BACK*.109,.016,Color.WHITE,COPPER,8)
		stud(back+Vector3.BACK*.109,.84)
		var elbow=back+Vector3(.014,0,.095)
		tube([elbow,elbow+Vector3(.04,-.032,0),elbow+Vector3(.051,-.093,-.012),elbow+Vector3(.041,-.196,-.036)],.008,OXIDE if i%2 else LIGHT,RUBBER)
	for x in [-.687,-.598,-.509,-.42]:
		rod(Vector3(x,1.3,.076),Vector3(x,1.591,.076),.014,LIGHT,COPPER,14)
		for y in [1.41,1.575]:
			rod(Vector3(x,y-.023,.076),Vector3(x,y+.015,.076),.024,OLD,ZINC,12)
		rod(Vector3(x,1.572,.076),Vector3(x,1.572,-.066),.02,OLD,ZINC)
	# The two feet behind the plate lead back to the rack, not the loose modules.
	for x in [.36,.68]:
		casting(Vector3(x,1.444,.108),Vector3(.039,.309,.047),.01,ZINC)
		casting(Vector3(x,1.496,.168),Vector3(.036,.19,.107),.014,IRON)
	casting(Vector3(.52,1.5,.184),Vector3(.416,.277,.047),.021,RUBBER)
	casting(Vector3(.52,1.5,.206),Vector3(.399,.258,.016),.022,COPPER)
	casting(Vector3(.52,1.5,.214),Vector3(.381,.242,.008),.016,JADE)
	casting(Vector3(.52,1.5,.221),Vector3(.361,.226,.013),.012,IRON,GRAPHITE)
	for side in [-1.,1.]:
		for y in [-1.,1.]:
			stud(Vector3(.52+side*.1605,1.5+y*.093,.228),.76,Basis(Vector3.BACK,side*.63+y)*FACE)

func tray():
	# Steel cradle. No raised front sill: the undersides are the
	# pickup sources. Leave room for all three hands and contacts.
	for x in [.15,.79]:
		casting(Vector3(x,1.04,.204),Vector3(.035,.44,.18),.01,IRON)
		for y in [.876,1.195,1.239]: stud(Vector3(x,y,.294),.72)
		casting(Vector3(x,.846,.196),Vector3(.064,.052,.209),.01,ZINC)
	soft(Vector3(.47,1.263,.214),Vector3(.705,.026,.222),.008,SHADE,ZINC)
	casting(Vector3(.47,1.266,.321),Vector3(.7,.02,.01),.005,IRON)
	for i in 3:
		# Module 1 is at world X -0.70; this casting is turned to face the player.
		var x=.70-.23*i
		soft(Vector3(x,1.278,.219),Vector3(.192,.004,.205),.011,Color.WHITE,RUBBER)
		for side in [-1,1]:
			var k=x+side*.091
			soft(Vector3(k,1.287,.205),Vector3(.011,.026,.168),.003,LIGHT,ZINC)
			soft(Vector3(k,1.297,.269),Vector3(.013,.008,.036),.003,Color.WHITE,ORANGE)
			stud(Vector3(k,1.299,.139),.31,Basis.IDENTITY)
		casting(Vector3(x,1.306,.107),Vector3(.158,.06,.017),.014,IRON)
		for n in 4:
			casting(Vector3(x-.03+n*.02,1.324,.117),Vector3(.009,.023,.004),.003,COPPER)
		for n in i+1:
			box(Vector3(x+(n-i*.5)*.023,1.266,.327),Vector3(.012,.017,.002),STRAW,PAINT,Basis(Vector3.BACK,-.46))

func power():
	# The stamped fuse drawer, witness latch and print slot have the
	# same faces as the existing socket / slip / sighting instrument.
	casting(Vector3(-.464,1.114,.112),Vector3(.42,.588,.196),.032,IRON)
	casting(Vector3(-.464,1.118,.196),Vector3(.39,.584,.049),.026,RUBBER)
	casting(Vector3(-.464,1.118,.217),Vector3(.375,.567,.024),.019,JADE)
	for x in [-.624,-.302]:
		for y in [1.369,1.227,.87]: stud(Vector3(x,y,.229),.86)
	casting(Vector3(-.448,.984,.238),Vector3(.298,.262,.038),.023,RUBBER)
	casting(Vector3(-.448,.985,.26),Vector3(.27,.237,.024),.02,IRON,OLD)
	for n in 13:
		casting(Vector3(-.557+n*.018,1.029,.276),Vector3(.009,.116,.01),.004,RUBBER)
	casting(Vector3(-.397,1.123,.258),Vector3(.26,.049,.079),.014,IRON)
	casting(Vector3(-.397,1.129,.28),Vector3(.239,.023,.063),.01,RUBBER)
	casting(Vector3(-.397,1.14,.288),Vector3(.224,.009,.051),.003,ZINC)
	casting(Vector3(-.675,.977,.23),Vector3(.247,.29,.179),.03,IRON)
	# Drum bearing, behind the inclined wheel. The spindle and the
	# swinging handle are still on well_drive's original axis.
	for n in 6:
		casting(Vector3(-.697,.883+.037*n,.29),Vector3(.22,.018,.088),.006,ZINC,OLD)
	for x in [-.181,-.207,-.233]:
		rod(Vector3(x,1.212,.142),Vector3(x,1.45,.142),.007,LIGHT,COPPER)
	tube([Vector3(-.124,1.448,.089),Vector3(-.167,1.466,.115),Vector3(-.24,1.466,.115),Vector3(-.272,1.417,.115),Vector3(-.272,1.31,.115)],.012,LIGHT,RUBBER)

func socket():
	# A deep recess and four sprung copper leaves, between the lips.
	# Module terminal centres land at -93 mm, leaving the serial exposed.
	casting(Vector3(0,.046,-.102),Vector3(.185,.16,.024),.019,IRON)
	casting(Vector3(0,.046,-.092),Vector3(.149,.127,.012),.012,RUBBER)
	for x in [-.067,.067]:
		casting(Vector3(x,.045,-.084),Vector3(.013,.112,.034),.004,ZINC)
		for y in [-.011,.096]: stud(Vector3(x,y,-.073),.43)
	for y in [-.007,.101]:
		casting(Vector3(0,y,-.081),Vector3(.146,.013,.018),.004,ZINC)
	for j in 4:
		var x=-.027+.018*j
		casting(Vector3(x,.044,-.084),Vector3(.014,.031,.006),.005,COPPER)
		box(Vector3(x,.044,-.079),Vector3(.010,.019,.004),INK,PAINT)
	for sign_x in [-1.,1.]:
		for y in [.026,.046,.066]:
			box(Vector3(sign_x*.066,y,-.066),Vector3(.008,.011,.002),STRAW,PAINT,Basis(Vector3.BACK,.49*sign_x))

func gauge():
	casting(Vector3(-.05,1.066,.096),Vector3(.257,.492,.196),.033,IRON)
	casting(Vector3(-.05,1.119,.194),Vector3(.241,.36,.046),.024,RUBBER)
	casting(Vector3(-.05,1.126,.215),Vector3(.225,.321,.041),.018,JADE)
	casting(Vector3(-.115,1.145,.235),Vector3(.097,.241,.018),.012,COPPER)
	casting(Vector3(-.115,1.145,.245),Vector3(.088,.232,.008),.012,RUBBER)
	casting(Vector3(-.115,1.145,.249),Vector3(.08,.227,.005),.009,GLAZE,PAPER)
	for n in 9:
		box(Vector3(-.102,1.222-.020*n,.252),Vector3(.037 if n%2==0 else .023,.003,.002),LACQUER,PAINT)
	rod(Vector3(-.145,1.039,.261),Vector3(-.145,1.251,.261),.004,Color.WHITE,ZINC)
	casting(Vector3(.024,1.154,.239),Vector3(.077,.183,.019),.012,IRON,GRAPHITE)
	for y in [1.046,1.26]: stud(Vector3(.024,y,.237),.77)
	casting(Vector3(-.05,1.099,.255),Vector3(.049,.216,.09),.012,RUBBER)
	for x in [-.086,-.014]:
		casting(Vector3(x,1.088,.287),Vector3(.018,.094,.11),.008,IRON)
		rod(Vector3(x-.012,1.12,.32),Vector3(x+.012,1.12,.32),.021,Color.WHITE,COPPER)
	rod(Vector3(-.104,1.12,.32),Vector3(.004,1.12,.32),.011,Color.WHITE,ZINC,8)
	for n in 5:
		casting(Vector3(-.05,.865+.016*n,.196),Vector3(.179,.009,.014),.004,RUBBER)
	# Meter through-lines under the plating.
	for x in [.067,.09]:
		rod(Vector3(x,.878,.143),Vector3(x,1.409,.143),.011,LIGHT,COPPER,16)
		for y in [1.025,1.356]: rod(Vector3(x,y-.014,.143),Vector3(x,y+.014,.143),.017,OLD,ZINC,10)

func handle():
	rod(Vector3.ZERO,Vector3(0,.091,0),.012,Color.WHITE,ZINC,16)
	rod(Vector3.ZERO,Vector3(0,.037,0),.02,Color.WHITE,RUBBER,12)
	rod(Vector3(-.056,.095,0),Vector3(.056,.095,0),.024,Color.WHITE,ORANGE,24)
	for end in [-1,1]:
		var at=Vector3(end*.045,.095,0)
		for i in 3:
			rod(at-Vector3.RIGHT*(.004+end*.011*i),at-Vector3.RIGHT*(end*.011*i),.025,Color.WHITE,RUBBER,20)
		rod(Vector3(end*.056,.095,0),Vector3(end*.059,.095,0),.017,Color.WHITE,COPPER,16)
		stud(Vector3(end*.059,.095,0),.68,Basis(Vector3.FORWARD,end*PI*.5))

func tuner():
	casting(Vector3(.47,.87,.156),Vector3(.39,.10,.199),.02,RUBBER)
	casting(Vector3(.47,1.061,.164),Vector3(.536,.32,.208),.034,JADE)
	casting(Vector3(.431,1.06,.266),Vector3(.416,.282,.032),.021,ZINC)
	casting(Vector3(.431,1.06,.278),Vector3(.404,.269,.028),.021,RUBBER)
	casting(Vector3(.431,1.06,.284),Vector3(.373,.237,.019),.021,GLAZE,Color("101d20"))
	for x in [.229,.626]:
		for y in [.929,1.189]: stud(Vector3(x,y,.282),.6)
	casting(Vector3(.684,1.06,.268),Vector3(.071,.294,.024),.011,IRON)
	casting(Vector3(.682,1.161,.275),Vector3(.045,.033,.021),.01,RUBBER)
	for y in [.971,1.038]:
		var at=Vector3(.682,y,.278)
		turn(at,[Vector2(.032,0),Vector2(.032,.006),Vector2(.027,.009),Vector2(.026,.028),Vector2(.022,.031),Vector2(0,.031)],Color.WHITE,ZINC,18,FACE)
		rod(at+Vector3.BACK*.031,at+Vector3.BACK*.035,.021,Color.WHITE,RUBBER,24)
		box(at+Vector3(.005,.009,.035),Vector3(.003,.019,.002),LIGHT,PAINT,Basis(Vector3.BACK,-.48))
	for n in 4:
		casting(Vector3(.682,1.083+n*.012,.279),Vector3(.044,.006,.01),.002,RUBBER)
