extends "res://scripts/campaign/casting_surface.gd"
## Taxi, luggage rack and a real run of hose from the 02 dispenser. All
## coordinates are measured from the corresponding car, +Z towards its nose.
const LEMON=Color("ffc243")
const BLUE=Color("25435e")
const RUST=Color("a73e2d")

func taximeter():
	for s in [-1,1]:
		box(Vector3(s*.818,.571,-.016),Vector3(.013,.112,1.768),BLUE)
		for j in 19:
			box(Vector3(s*.826,.542+.056*(j%2),-.824+.09*j),Vector3(.006,.053,.085),IVORY)
		rod(Vector3(s*.18,1.208,-.124),Vector3(s*.18,1.245,-.124),.022,INK)
	soft(Vector3(0,1.24,-.14),Vector3(.591,.054,.304),.067,INK,PAINT)
	soft(Vector3(0,1.339,-.14),Vector3(.529,.174,.266),.047,LEMON,GLAZE,Basis.IDENTITY,.037)
	# Little red dash flag. No floating quest arrow above a real taxi.
	box(Vector3(.38,.829,.926),Vector3(.21,.096,.033),RUST)

func missing_wheel():
	# Bare disc, central cap, caliper, and five exposed threaded studs.
	var hub=Vector3(.692,.265,1.193)
	turn(hub,[Vector2(0,-.05),Vector2(.132,-.05),Vector2(.139,-.034),Vector2(.139,.019),
		Vector2(.129,.027),Vector2(.082,.027),Vector2(.076,.045),Vector2(0,.047)],LIGHT,ZINC,32,AXLE)
	rod(hub+Vector3.RIGHT*.045,hub+Vector3.RIGHT*.068,.039,Color.WHITE,IRON,16)
	for n in 5:
		var place=hub+Vector3(.043,.054,0).rotated(Vector3.RIGHT,n*TAU/5)
		rod(place,place+Vector3.RIGHT*.039,.009,Color.WHITE,ZINC,8)
	box(hub+Vector3(0,.039,-.118),Vector3(.113,.121,.045),RUST)
	# Bottle jack and the paired axle stands take the weight at the sill,
	# leaving the pedestrian gap down the east side open.
	for z in [.746,1.621]:
		var foot=Vector3(.643,.015,z)
		soft(foot,Vector3(.247,.028,.229),.018,Color.WHITE,ORANGE)
		for s in [-1,1]:
			rod(foot+Vector3(.089*s,.012,0),foot+Vector3.UP*.141,.027,LEMON)
		rod(foot+Vector3.UP*.107,foot+Vector3.UP*.193,.04,SHADE,ZINC)
		box(foot+Vector3.UP*.18,Vector3(.176,.028,.126),INK)
	var jack=Vector3(.784,.016,.346)
	soft(jack,Vector3(.386,.036,.174),.032,RUST)
	rod(jack,jack+Vector3.UP*.136,.071,RUST)
	rod(jack+Vector3.UP*.097,jack+Vector3.UP*.174,.039,LIGHT,ZINC)
	rod(jack+Vector3(.118,.029,0),jack+Vector3(.336,.307,0),.018,RUST)
	rod(jack+Vector3(.282,.236,0),jack+Vector3(.385,.369,0),.024,INK)
	for side in [-1,1]:
		for end in [-1,1]:
			var edge=Vector3(side*.69,.061,-1.246+end*.246)
			box(edge,Vector3(.206,.131,.128),LEMON,PAINT,Basis(Vector3.RIGHT,.53*end))
			box(edge+Vector3(0,.039,.011*end),Vector3(.049,.085,.133),INK,PAINT,Basis(Vector3.RIGHT,.53*end))
	# Recessed magnet tray with the loose nuts, inside the open arch.
	var dish=Vector3(.867,.008,1.19)
	turn(dish,[Vector2(0,0),Vector2(.118,0),Vector2(.126,.041),Vector2(.11,.042),Vector2(.105,.014),Vector2(0,.013)],Color.WHITE,ZINC,18)
	for i in 5:
		stud(dish+Vector3(.068,.017,0).rotated(Vector3.UP,TAU*i/5.),1.56,Basis.IDENTITY)

func luggage():
	for x in [-.531,.531]:
		for z in [.218,-.676]:
			var foot=Vector3(x,1.194,z)
			rod(foot,foot+Vector3.UP*.084,.036,INK)
			rod(foot+Vector3(-.147,0,0),foot+Vector3(.147,0,0),.014,INK)
		rod(Vector3(x,1.266,-.849),Vector3(x,1.266,.407),.023,LIGHT,ZINC)
	for i in 6:
		rod(Vector3(-.658,1.292,-.808+.23*i),Vector3(.658,1.292,-.808+.23*i),.019,SHADE,ZINC)
	# Tied-down suitcase, canvas roll and a folded quilt.
	soft(Vector3(-.237,1.463,-.261),Vector3(.819,.309,.951),.082,Color("a66e47"),PAINT,Basis.IDENTITY,.034)
	soft(Vector3(-.237,1.519,-.261),Vector3(.83,.022,.969),.081,Color("744228"))
	soft(Vector3(.394,1.425,-.197),Vector3(.428,.233,.903),.069,Color("b8a47b"),CLOTH,Basis.IDENTITY,.061)
	rod(Vector3(.378,1.672,-.701),Vector3(.378,1.672,.277),.159,BLUE,CLOTH,18)
	for i in 2:
		var z=-.557+i*.638
		for x in [-.488,.015]:
			box(Vector3(x,1.62,-.261),Vector3(.046,.015,.881),Color("653924"))
			for end in [-1,1]:
				box(Vector3(x,1.452,-.261+end*.477),Vector3(.046,.258,.024),Color("714223"))
				box(Vector3(x,1.503,-.261+end*.491),Vector3(.074,.057,.011),Color.WHITE,COPPER)
		tube([Vector3(-.638,1.292,z),Vector3(-.629,1.561,z),Vector3(-.528,1.64,z),
			Vector3(.35,1.845,z),Vector3(.514,1.809,z),Vector3(.621,1.502,z),Vector3(.639,1.288,z)],.018,LEMON,CLOTH)

func hose():
	var socket=Vector3(.803,.636,-1.092)
	rod(socket,socket+Vector3.RIGHT*.045,.092,INK)
	box(socket+Vector3(.071,.029,.112),Vector3(.143,.146,.017),IVORY,PAINT,Basis(Vector3.UP,-.15))
	var spout=socket+Vector3(.237,.124,0)
	tube([socket,socket+Vector3.RIGHT*.13,spout],.023,LIGHT,ZINC)
	tube([spout,spout+Vector3(.084,-.016,0),spout+Vector3(.229,-.204,0)],.045,RUST,PAINT)
	tube([spout,spout+Vector3(.035,-.188,0),spout+Vector3(.216,-.209,0)],.014,INK)
	var handle=spout+Vector3(.224,-.19,0)
	tube([handle,handle+Vector3(.069,-.079,0),Vector3(1.45,.233,-1.183),
		Vector3(1.511,.128,-1.231),Vector3(1.643,.085,-1.332),Vector3(1.841,.102,-1.43),
		Vector3(2.,.311,-1.472),Vector3(2.17,.891,-1.501),Vector3(2.31,1.82,-1.52),
		Vector3(2.46,2.195,-1.51),Vector3(2.592,2.297,-1.48),Vector3(2.86,2.31,-1.44)],.022,INK,RUBBER)
