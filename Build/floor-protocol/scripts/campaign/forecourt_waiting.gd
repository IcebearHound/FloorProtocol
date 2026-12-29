extends "res://scripts/campaign/casting_surface.gd"
## Street-side waiting room, built on the shop's 125 mm step. Local origin
## is under the receipt. The visible paper and the host's hit volume coincide.
const VERMILION=Color("bd3924")
const CREAM=Color("f6e6c4")
const BLUE=Color("36567c")
const HONEY=Color("eeb452")

func shade():
	var canvas=Basis(Vector3.RIGHT,.228)
	for x in [-3.644,.918]:
		box(Vector3(x,2.65,-.947),Vector3(.064,.783,.067),INK)
		rod(Vector3(x,2.361,-.91),Vector3(x,2.557,.487),.021,SHADE,ZINC)
		rod(Vector3(x,2.917,-.918),Vector3(x,2.556,.551),.025,INK)
	rod(Vector3(-3.878,2.546,.543),Vector3(1.114,2.546,.543),.027,INK)
	for i in 21:
		var x=-3.74+i*.238
		var tint=VERMILION if i%2==0 else CREAM
		box(Vector3(x,2.764,-.223),Vector3(.238,.043,1.626),tint,CLOTH,canvas)
		casting(Vector3(x,2.455,.581),Vector3(.237,.247,.024),.058,CLOTH,tint)
	# Service board is lettered separately, facing the pump lanes.
	casting(Vector3(-1.39,2.449,.614),Vector3(2.441,.394,.046),.031,IRON)
	casting(Vector3(-1.39,2.449,.642),Vector3(2.407,.356,.017),.024,PAINT,CREAM)
	for s in [-1,1]: stud(Vector3(-1.39+1.118*s,2.438,.649),1.3)

func rest_stop():
	shade()
	# Separate trestle for the stubs. Keep the shop door clear on its right.
	for x in [-.429,.427]:
		for z in [-.317,.033]:
			rod(Vector3(x,0,z),Vector3(x,.873,z),.032,INK)
			rod(Vector3(x,.007,z),Vector3(x,.067,z),.039,Color.WHITE,RUBBER)
		rod(Vector3(x,.193,-.316),Vector3(x,.193,.031),.019,INK)
	rod(Vector3(-.429,.186,-.306),Vector3(.429,.186,-.306),.017,INK)
	soft(Vector3(0,.86,-.121),Vector3(1.07,.087,.564),.037,Color.WHITE,WOOD)
	box(Vector3(0,.758,.108),Vector3(.97,.147,.043),VERMILION)
	# The board swings in two little saddles. Its hinge stays on the
	# counter even after the driver lets go to catch the falling cup.
	for x in [-.292,.292]:
		soft(Vector3(x,.912,.062),Vector3(.037,.02,.107),.007,Color.WHITE,ZINC)
		rod(Vector3(x-.022,.925,.062),Vector3(x+.022,.925,.062),.019,Color.WHITE,COPPER,10)
	# Lacquered slat bench, worn steel feet, a painted folding stool.
	for x in [-2.958,-1.171]:
		tube([Vector3(x,.007,-.808),Vector3(x,.48,-.746),Vector3(x,.494,-.319),Vector3(x,.007,-.288)],.028,BLUE,PAINT)
		rod(Vector3(x,.206,-.718),Vector3(x,.982,-.844),.026,BLUE,PAINT)
		rod(Vector3(x,.029,-.786),Vector3(x,.029,-.269),.021,SHADE,ZINC)
	for i in 4:
		box(Vector3(-2.066,.515,-.758+i*.14),Vector3(2.12,.072,.12),Color("dea361"),WOOD)
	for i in 3:
		box(Vector3(-2.066,.632+.129*i,-.741-.021*i),Vector3(2.12,.11,.042),Color("eda568"),WOOD,Basis(Vector3.RIGHT,-.158))
		for x in [-2.958,-1.171]: stud(Vector3(x,.632+.129*i,-.716-.021*i))
	for x in [.663,.907]:
		for d in [-1,1]:
			rod(Vector3(x,0,-.576+d*.126),Vector3(x,.381,-.576-d*.126),.017,LIGHT,ZINC)
	soft(Vector3(.791,.386,-.576),Vector3(.352,.051,.31),.055,VERMILION)
	# A vacuum flask with a bail. The cup sits beside the driver's half.
	var tea=Vector3(-.376,.901,-.189)
	turn(tea,[Vector2(.074,0),Vector2(.088,.026),Vector2(.088,.288),Vector2(.062,.335),
		Vector2(.043,.337)],VERMILION,PAINT,16)
	rod(tea+Vector3.UP*.314,tea+Vector3.UP*.366,.062,CREAM,PAINT,16)
	tube([tea+Vector3(.064,.274,0),tea+Vector3(.128,.24,0),tea+Vector3(.128,.114,0),tea+Vector3(.067,.098,0)],.014,CREAM,PAINT)
	for y in [.029,.231,.288]:
		rod(tea+Vector3.UP*y,tea+Vector3.UP*(y+.011),.089,LIGHT,ZINC,16)
	flowers(Vector3(-3.566,0,-.512))
	flowers(Vector3(.812,0,-.137))

func drink_cup():
	var drink=Vector3.ZERO
	turn(drink,[Vector2(.032,0),Vector2(.046,.114),Vector2(.043,.115),Vector2(.039,.079),Vector2(0,.079)],CREAM,PAINT,16)
	rod(drink+Vector3.UP*.045,drink+Vector3.UP*.068,.041,VERMILION,PAINT,16)

func spilled():
	var brown=Color("99502a")
	rod(Vector3.ZERO,Vector3.UP*.0017,.067,brown,GLAZE,17)
	for p in [Vector3(-.063,0,.002),Vector3(.061,0,.017),Vector3(.129,0,.026)]:
		rod(p,p+Vector3.UP*.0013,.038 if absf(p.x)<.1 else .009,brown,GLAZE,13)

func handbag():
	# The handles fold forward against a well-used leather clasp.
	var russet=Color("843d32")
	soft(Vector3.ZERO,Vector3(.359,.225,.159),.046,russet,CLOTH,Basis.IDENTITY,.033)
	soft(Vector3(0,.036,.076),Vector3(.336,.114,.025),.035,Color("9c5642"),CLOTH)
	casting(Vector3(0,-.019,.095),Vector3(.054,.036,.019),.007,COPPER)
	for side in [-1,1]:
		var z=.053*side
		tube([Vector3(-.1,.093,z),Vector3(-.075,.19,z),Vector3(-.048,.204,z),Vector3(.043,.204,z),Vector3(.074,.193,z),Vector3(.1,.096,z)],.009,russet,CLOTH)
	for x in [-.133,.133]: stud(Vector3(x,.053,.089))

func flowers(base: Vector3):
	turn(base,[Vector2(.14,0),Vector2(.209,.311),Vector2(.234,.312),Vector2(.234,.362),Vector2(.208,.362),Vector2(.205,.331),Vector2(0,.333)],Color("ad5335"),PAINT,16)
	rod(base+Vector3.UP*.325,base+Vector3.UP*.338,.204,Color("4c3626"),PAINT,16)
	for i in 13:
		var a=i*2.396
		var stem=Vector3(.13*cos(a),.33,.13*sin(a))
		var tip=base+stem+Vector3(.091*cos(a),.181+.15*sin(i*3.75),.07*sin(a))
		rod(base+stem,tip,.008,Color("475538"),PAINT,5)
		for s in [-1,1]:
			var leaf=Basis(Vector3.UP,a+s*.851)*Basis(Vector3.BACK,-.553)
			box(tip-Vector3.UP*.094-leaf.x*.039,Vector3(.167,.013,.056),Color("798749") if i%2 else Color("506037"),PAINT,leaf)
		if i%3==0: continue
		turn(tip,[Vector2(.018,-.045),Vector2(.06,.006),Vector2(.043,.039),Vector2(0,.043)],HONEY if i%2==1 else Color("e86322"),PAINT,7)

func stub():
	# Two sheets of carbon, board clip, perforated stub and a grease-pencil ring.
	casting(Vector3(0,0,-.019),Vector3(.56,.41,.028),.022,WOOD)
	rod(Vector3(-.296,-.205,0),Vector3(.296,-.205,0),.009,Color.WHITE,ZINC,10)
	box(Vector3(.009,.002,.001),Vector3(.502,.378,.013),Color("eaa99a"))
	box(Vector3(0,0,.011),Vector3(.515,.363,.009),CREAM)
	for y in [-.067,.063]:
		box(Vector3(0,y,.016),Vector3(.476,.003,.001),Color("af8772"))
	for i in 25: box(Vector3(.152,-.161+.013*i,.016),Vector3(.003,.008,.001),Color("a77868"))
	casting(Vector3(0,.181,.029),Vector3(.124,.052,.027),.009,ZINC)
	box(Vector3(0,.17,.046),Vector3(.106,.012,.009),INK)
	for i in 21:
		var a=i*TAU/21.
		var b=(i+1)*TAU/21.
		rod(Vector3(.204+.044*cos(a),.001+.044*sin(a),.019),Vector3(.204+.044*cos(b),.001+.044*sin(b),.019),.002,VERMILION,PAINT,4)
