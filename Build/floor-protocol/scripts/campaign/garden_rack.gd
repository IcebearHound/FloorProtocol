extends "res://scripts/campaign/casting_surface.gd"
## Garage west wall, looking from the aisle. The original colliders are
## retained. Bundle by footprint, not by bolt; hide only the old visuals.
# The outside slab passes through the room under 15.5 cm of finish.
const DECK=preload("res://scripts/campaign/garden_plan.gd").LEVEL+.002
const RACK=Basis(Vector3.UP,PI*.5)
const GRIP=Color("32413a")
const ASH=Color("d69c57")
const RED=Color("be4727")
const FOAM=Color("d9d3b3")
const TOOL=Color("b3c1ba")
const BAND=Color("48846b")
const RELIEF=["hose","hose_01","Rake","Rake_01","Shovel","Ladder","Ladder_01","Paint_pot","Plastic_Boat","Mower","Petrol_Can","Petrol_Can_01"]

static func fit(home: Node3D,visual: Node3D,layer: int):
	for key in RELIEF: visual.get_node(key).hide()
	var wall=Node3D.new(); wall.name="GardenRack"
	wall.transform=Transform3D(RACK,Vector3(-7.478,0,0))
	home.add_child(wall)
	var hang=new()
	hang.ladder(-4.04,2.54,.607,9)
	hang.ladder(-3.229,1.16,.396,4)
	hang.mount(wall,"Rungs",layer,16)
	hang=new()
	hang.reel(-1.307,1.397,.266,4)
	hang.reel(-2.349,1.469,.351,5)
	hang.mount(wall,"Hoses",layer,16)
	hang=new()
	hang.rack()
	hang.pail()
	hang.mount(wall,"Gardening",layer,16)
	hang=new()
	hang.mower()
	hang.pose.origin=Vector3(4.634,DECK,.373)
	hang.can(Color("528675"))
	for i in 2:
		# Narrow pressed-steel cans turn across the rear of the bag.
		var basis=Basis(Vector3.UP,PI/2)*Basis.from_scale(Vector3(.871,.805,.545))
		hang.pose=Transform3D(basis,Vector3(6.269+.288*i,DECK,.296))
		hang.can([Color("c19048"),Color("a53f2e")][i])
	hang.mount(wall,"GrassCutter",layer,16)
	contacts(wall,layer)

func ladder(x: float,h: float,width: float,steps: int):
	var angle=-atan2(.16,h)
	var tilt=Basis(Vector3.RIGHT,angle)
	var base=Vector3(x,DECK+.0035*cos(angle)+.049*absf(sin(angle)),.217)
	var alloy=Color.WHITE
	for side in [-1.,1.]:
		var mid=base+tilt*Vector3(width*.5*side,h*.5,0)
		soft(mid,Vector3(.05,h,.082),.006,alloy,ZINC,tilt)
		for edge in [-1.,1.]:
			box(mid+tilt*Vector3(.017*edge,0,.042),Vector3(.004,h-.035,.005),TOOL,ZINC,tilt)
		for end in [-1.,1.]:
			var foot=mid+tilt*Vector3(0,(h*.5-.038)*end,0)
			soft(foot,Vector3(.064,.083,.098),.01,alloy,RUBBER,tilt)
			box(foot+tilt*Vector3(0,-.032*end,.05),Vector3(.059,.009,.003),RED,PAINT,tilt)
		for j in 3:
			box(mid+tilt*Vector3(0,.196-.028*j,.042),Vector3(.03,.019,.002),RED if not j else FOAM,PAINT,tilt)
	for i in steps:
		var rung=base+tilt*Vector3(0,(i+.61)*h/(steps+.16),0)
		soft(rung,Vector3(width,.04,.071),.007,alloy,ZINC,tilt)
		for j in 3:
			box(rung+tilt*Vector3(0,.021,.017*(j-1)),Vector3(width-.054,.003,.006),TOOL,ZINC,tilt)
		for side in [-1.,1.]:
			stud(rung+tilt*Vector3(width*.5*side,0,.041),.82,tilt*FACE)
			if i in [0,steps-2]:
				var point=rung+tilt*Vector3((width*.5-.086)*side,0,-.026)
				var low=rung+tilt*Vector3((width*.5-.019)*side,-.133,-.026)
				rod(point,low,.012,TOOL,ZINC)

func reel(x: float,high: float,radius: float,turns: int):
	# Rubber sags below the saddle. Advance in depth instead of cloning
	# closed rings, then bring the actual end down to a crimped spray gun.
	var origin=Vector3(x,high-.034,.055)
	var hose=Color("407761") if turns==4 else Color("25564f")
	casting(origin+Vector3(0,-.093,-.038),Vector3(.208,.286,.035),.027,IRON)
	for side in [-1,1]:
		stud(origin+Vector3(.071*side,-.197,-.02),1.13)
	rod(origin-Vector3.BACK*.046,origin+Vector3.BACK*.189,.05,Color.WHITE,ZINC,24)
	casting(origin+Vector3(0,.024,.185),Vector3(.181,.144,.028),.026,ORANGE)
	stud(origin+Vector3(0,.006,.2),1.19)
	var path=PackedVector3Array()
	var stripe=PackedVector3Array()
	for i in 42*turns+11:
		var a=TAU*(i-10)/42.
		var sag=.495 if turns==4 else .571
		var z=.031*i/42.
		var p=origin+Vector3(sin(a)*radius*(1.0-.219*cos(a)),.072-(1.-cos(a))*sag+.009*sin(2.*a),z)
		path.append(p)
		stripe.append(p+Vector3.BACK*.0135)
	var lead=origin+Vector3(0,.072,.031*turns+.009)
	for step in [Vector3(.115,.001,.007),Vector3(.222,-.049,.013),Vector3(.289,-.185,.026),Vector3(.273,-.298,.048),Vector3(.183,-.389,.094),Vector3(.143,-.472,.098),Vector3(.125,-.612,.1)]:
		path.append(lead+step)
		stripe.append(path[-1]+Vector3.BACK*.0135)
	sweep(path,.0145,hose,PAINT,10)
	sweep(stripe,.002,Color("9bb765"),PAINT,5)
	for i in [0,1]:
		var p=path[0 if i==0 else -1]
		var along=(p-path[1 if i==0 else -2]).normalized()
		var plane=Basis.looking_at(-along)*FACE
		turn(p,[Vector2(.02,-.028),Vector2(.022,-.023),Vector2(.022,.006),Vector2(.017,.012),Vector2(.017,.029),Vector2(.008,.03)],Color.WHITE,COPPER,16,plane)
		rod(p-along*.03,p-along*.018,.021,Color.WHITE,RUBBER)
		if i==0: continue
		var tip=p+along*.114
		rod(p+along*.019,tip,.023,GRIP,GLAZE,14)
		rod(tip-Vector3.RIGHT*.044,tip+Vector3.RIGHT*.104,.027,RED,PAINT,16)
		rod(tip+Vector3.RIGHT*.086,tip+Vector3.RIGHT*.137,.038,Color.WHITE,RUBBER,18)
		rod(tip+Vector3.RIGHT*.136,tip+Vector3.RIGHT*.145,.031,Color.WHITE,COPPER,18)
		rod(tip+Vector3.RIGHT*.038,p+Vector3.RIGHT*.045+along*.056,.008,Color.WHITE,ZINC)

func rack():
	casting(Vector3(-.016,1.432,.034),Vector3(1.694,.159,.07),.017,IRON)
	for x in [-.796,-.358,.201,.754]: stud(Vector3(x,1.438,.068),1.2)
	for i in 3:
		var x=[-.635,-.079,.545][i]
		var head=[1.903,1.917,2.106][i]
		var heel=[.739,.626,.563][i]
		var z=.164
		var start=Vector3(x,heel,z)
		var top=Vector3(x,head,z)
		rod(start,top,.021,ASH if i!=1 else FOAM,WOOD,14)
		rod(start-Vector3.UP*.07,start+Vector3.UP*.114,.024,TOOL,ZINC,14)
		rod(top-Vector3.UP*.12,top,.024,GRIP,GLAZE,14)
		for j in 3:
			var a=top-Vector3.UP*(.09+.012*j)
			rod(a,a+Vector3.UP*.005,.0245,Color.WHITE,RUBBER)
		for s in [-1.,1.]:
			var p=Vector3(x+s*.035,1.431,.066)
			rod(p,p+Vector3.BACK*.105,.016,Color.WHITE,ZINC,14)
			rod(p+Vector3.BACK*.076,p+Vector3.BACK*.107,.017,RED,PAINT,12)
		match i:
			0:
				# Two clipped corners and a rolled shoulder. Build both
				# faces of the gently dished shovel rather than a cube.
				for s in [-1.,1.]:
					var c=top+Vector3(s*.068,.136,0)
					rod(top-Vector3.UP*.039,c,.017,Color.WHITE,RUBBER)
					rod(c,c-Vector3.RIGHT*s*.073,.023,GRIP,GLAZE,12)
				rod(start+Vector3(-.131,-.017,0),start+Vector3(.131,-.017,0),.014,Color.WHITE,ZINC,16)
				blade(start)
			1:
				rod(start-Vector3.RIGHT*.224,start+Vector3.RIGHT*.224,.017,TOOL,ZINC)
				for side in [-1,1]:
					rod(start+Vector3.UP*.142,start+Vector3.RIGHT*.137*side,.01,Color.WHITE,ZINC)
				for j in 13:
					var at=start+Vector3(.035*(j-6),0,0)
					sweep(PackedVector3Array([at,at+Vector3(0,-.063,.012),at+Vector3(0,-.103,.058)]),.0068,TOOL,ZINC,6)
			2:
				rod(start-Vector3.RIGHT*.048,start+Vector3.RIGHT*.048,.043,RED,PAINT)
				rod(start+Vector3(-.256,-.202,0),start+Vector3(.256,-.202,0),.012,Color.WHITE,ORANGE)
				for j in 21:
					var stem=start+Vector3(.0027*(j-10),0,0)
					var end=stem+Vector3(.032*(j-10),-.309+.0005*(j-10)*(j-10),0)
					sweep(PackedVector3Array([stem,end,end+Vector3(0,-.056,.049)]),.0064,RED,PAINT,6)

func blade(at: Vector3):
	use(ZINC)
	var rows=[Vector2(0,.126),Vector2(-.077,.143),Vector2(-.272,.144),Vector2(-.321,.114)]
	for face in [-1.,1.]:
		var start=count
		for row in rows:
			for j in 13:
				var u=(j-6)/6.
				var p=Vector3(u*row.y,row.x,.041*u*u+face*.003)
				point(at+p,Vector3(-.58*u,0,1)*face,TOOL)
		for k in 3:
			for j in 12:
				var i=start+k*13+j
				if face>0:
					tri(i,i+1,i+13); tri(i+1,i+14,i+13)
				else:
					tri(i,i+13,i+1); tri(i+1,i+13,i+14)
	for side in [-1.,1.]:
		var edge=PackedVector3Array()
		for row in rows: edge.append(at+Vector3(side*row.y,row.x,.041))
		sweep(edge,.004,TOOL,ZINC)
	var lip=PackedVector3Array()
	for i in 13:
		var u=(i-6)/6.
		lip.append(at+Vector3(u*.114,-.321,.041*u*u))
	sweep(lip,.004,TOOL,ZINC)

func pail():
	var at=Vector3(1.215,DECK,.239)
	turn(at,[Vector2(.161,.0),Vector2(.166,.012),Vector2(.175,.302),Vector2(.17,.33),Vector2(0,.33)],FOAM,PAINT,32)
	for y in [.015,.3,.339]:
		rod(at+Vector3.UP*(y-.009),at+Vector3.UP*y,.179,Color.WHITE,ZINC,32)
	rod(at+Vector3.UP*.338,at+Vector3.UP*.349,.167,BAND,PAINT,32)
	turn(at,[Vector2(.168,.052),Vector2(.175,.159),Vector2(.176,.174)],Color("22605b"),PAINT,32)
	for x in [-.09,-.036,.061]:
		var dir=Vector3(x,0,sqrt(.172*.172-x*x))
		rod(at+dir+Vector3.UP*.332,at+dir+Vector3.UP*(.211+x*.46),.009,BAND,PAINT,9)
	var wire=PackedVector3Array()
	for i in 21:
		var a=PI*i/20.
		wire.append(at+Vector3(cos(a)*.184,.256-.133*sin(a),sin(a)*.19))
	sweep(wire,.0053,Color.WHITE,ZINC)
	for side in [-1.,1.]:
		var p=at+Vector3(.171*side,.256,0)
		rod(p,p+Vector3.RIGHT*.018*side,.018,TOOL,ZINC)
	rod(at+Vector3(-.062,.124,.187),at+Vector3(.062,.124,.187),.013,FOAM,PAINT)

func can(paint: Color):
	var foot=Vector3.UP*.2295
	soft(foot,Vector3(.418,.459,.272),.043,paint,GLAZE,Basis.IDENTITY,.021)
	for y in [-.206,.166]:
		soft(foot+Vector3.UP*y,Vector3(.429,.037,.297),.046,paint,JADE)
	for z in [-.073,0.,.073]:
		var a=foot+Vector3(-.138,.215,z)
		sweep(PackedVector3Array([a,a+Vector3(.014,.076,0),a+Vector3(.042,.105,0),a+Vector3(.224,.105,0),a+Vector3(.247,.052,0),a+Vector3(.251,-.011,0)]),.018,paint,JADE)
	var cap=foot+Vector3(.163,.243,0)
	rod(cap-Vector3.UP*.028,cap+Vector3.UP*.02,.047,paint,JADE,20)
	rod(cap+Vector3.UP*.02,cap+Vector3.UP*.06,.052,Color.WHITE,ORANGE,16)
	for side in [-1.,1.]:
		var face=foot+Vector3(0,-.022,side*.137)
		for i in [-1.,1.]:
			rod(face+Vector3(-.152,i*.131,0),face+Vector3(.152,-i*.131,0),.012,paint,JADE)
		casting(face+Vector3.BACK*side*.009,Vector3(.109,.076,.014),.008,ZINC)
		box(face+Vector3.BACK*side*.017,Vector3(.074,.026,.004),RED)

func mower():
	var at=Vector3(5.361,DECK+.1645,.398)
	var shade=Color("783324")
	soft(at,Vector3(.843,.149,.502),.098,RED,PAINT,Basis.IDENTITY,.027)
	soft(at-Vector3.UP*.052,Vector3(.854,.047,.515),.071,shade,PAINT)
	soft(at+Vector3.UP*.093,Vector3(.611,.079,.428),.073,RED,PAINT)
	for s in [-1.,1.]:
		var axle=at+Vector3(.303*s,-.032,0)
		rod(axle-Vector3.BACK*.298,axle+Vector3.BACK*.298,.025,TOOL,ZINC)
		for side in [-1.,1.]:
			var hub=axle+Vector3.BACK*.297*side
			turn(hub,[Vector2(.067,-.042),Vector2(.115,-.043),Vector2(.131,-.021),Vector2(.131,.027),Vector2(.114,.043),Vector2(.068,.043)],Color.WHITE,RUBBER,20,FACE)
			rod(hub-Vector3.BACK*.043,hub+Vector3.BACK*.043,.084,TOOL,ZINC,20)
			stud(hub+Vector3.BACK*.042*side,1.9,FACE if side>0 else Basis(Vector3.RIGHT,-PI/2))
			for i in 18:
				var rot=Basis(Vector3.BACK,i*TAU/18.)
				box(hub+rot.y*.129,Vector3(.022,.007,.065),GRIP,RUBBER,rot)
				if i%3==0: box(hub+rot.y*.051+Vector3.BACK*.043*side,Vector3(.017,.024,.003),GRIP,PAINT,rot)
	# Starter shroud: stamped slots, central cap, intake and spark lead.
	var core=at+Vector3(-.057,.131,0)
	soft(core+Vector3.UP*.075,Vector3(.334,.169,.279),.049,TOOL,ZINC)
	for i in 6:
		soft(core+Vector3.UP*(.044+i*.02),Vector3(.36,.009,.308),.014,TOOL,ZINC)
	turn(core,[Vector2(.185,.13),Vector2(.196,.139),Vector2(.196,.223),Vector2(.169,.271),Vector2(.151,.277),Vector2(0,.277)],Color.WHITE,IRON,28)
	for j in 19:
		var rot=Basis(Vector3.UP,j*TAU/19.)
		box(core+rot.z*.113+Vector3.UP*.278,Vector3(.017,.003,.072),INK,RUBBER,rot)
	rod(core+Vector3.UP*.269,core+Vector3.UP*.29,.062,Color.WHITE,ORANGE,24)
	soft(core+Vector3(-.202,.143,.044),Vector3(.102,.139,.131),.021,Color.WHITE,RUBBER)
	sweep(PackedVector3Array([core+Vector3(-.211,.166,.099),core+Vector3(-.235,.136,.19),core+Vector3(-.168,.097,.224),core+Vector3(.136,.039,.195),core+Vector3(.186,.158,.146)]),.012,INK,RUBBER)
	soft(core+Vector3(.246,.137,.033),Vector3(.129,.212,.248),.031,shade,PAINT)
	rod(core+Vector3(.246,.237,.065),core+Vector3(.246,.269,.065),.052,Color.WHITE,RUBBER,16)
	var bag=at+Vector3(.558,.122,0)
	soft(bag,Vector3(.448,.282,.364),.071,Color("354541"),CLOTH,Basis(Vector3.BACK,.109),.062)
	soft(bag+Vector3(-.025,.136,0),Vector3(.481,.041,.394),.036,GRIP,PAINT,Basis(Vector3.BACK,.109))
	for z in [-.226,.226]:
		var frame=at+Vector3(.178,.071,z)
		var run=PackedVector3Array([frame,frame+Vector3(.207,.312,0),frame+Vector3(.392,.493,0),frame+Vector3(.625,.818,0),frame+Vector3(.659,.834,0),frame+Vector3(.665,.834,-z)])
		sweep(run,.018,TOOL,ZINC)
		rod(run[1],run[1].lerp(run[2],.36),.027,Color.WHITE,RUBBER)
		stud(run[1]+Vector3.BACK*.013,1.6)
	rod(at+Vector3(.843,.905,-.209),at+Vector3(.843,.905,.209),.026,GRIP,RUBBER,16)
	rod(at+Vector3(.808,.866,-.16),at+Vector3(.808,.866,.16),.013,RED,PAINT)
	for s in [-1,1]: rod(at+Vector3(.808,.866,.16*s),at+Vector3(.752,.819,.227*s),.011,RED,PAINT)

# Plan dimensions in west-wall coordinates, at the actual finished floor.
static func contacts(wall: Node3D,layer: int):
	var pen=preload("res://scripts/campaign/contact_felt.gd").new()
	pen.patch(Vector3(5.505,DECK,.391),.9,.531,.46)
	for side in [-1.,1.]:
		for s in [-1.,1.]:
			pen.patch(Vector3(5.361+.303*s,DECK,.398+.297*side),.132,.094,.89)
		pen.patch(Vector3(-4.04+.3035*side,DECK,.22),.095,.093,.69)
		pen.patch(Vector3(-3.229+.198*side,DECK,.22),.088,.106,.69)
	for i in 2: pen.patch(Vector3(6.269+.288*i,DECK,.296),.144,.297,.74,true)
	pen.patch(Vector3(4.634,DECK,.373),.339,.237,.76,true)
	pen.patch(Vector3(1.215,DECK,.239),.25,.257,.68)
	pen.patch(Vector3(2.068,DECK,.277),.687,.417,.82,true)
	pen.patch(Vector3(3.507,DECK,.412),1.11,.652,.33,true)
	# The ferrules take a sharper imprint than the work surface.
	for x in [2.767,4.247]:
		for z in [.109,.723]: pen.patch(Vector3(x,DECK,z),.124,.13,.76)
	pen.lay(wall,"FloorContacts",layer)
