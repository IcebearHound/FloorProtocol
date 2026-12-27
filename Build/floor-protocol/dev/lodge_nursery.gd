extends "res://dev/lodge_joinery.gd"
## Potting shed and attached cold house. The long south-facing bench and
## the roof lantern are visible from the path to the two leaf bags.
const Rack=preload("res://scripts/campaign/garden_rack.gd")
const REAR=-3.72
const LEFT=-2.72
const PARTY=-.44
const RIGHT=2.54
const APEX=3.76
const BED=2.47
const SHELF=1.445
const MID=(LEFT+PARTY)*.5
const FRONT=.54
const LINTEL=2.67
const FALL=.081
const SAND=Color("e4dcb9")
const GREEN=Color("245c4d")
const DARK=Color("193f3b")
const WASH_BAG=Color("e4d3ac")
const LEAVES=[Color("668943"),Color("457e46"),Color("4f7940"),Color("789f47"),Color("92a956")]
const BLOOM=[Color("ffbe40"),Color("f98534"),Color("f37561"),Color("ffeed4"),Color("e49caf")]

func build(parent: Node3D):
	start(parent,"PottingHouse",Lodges.NURSERY)
	mark("Staff",Vector3(.314,.018,.552))
	mark("Queue",Vector3(.314,.035,2.103))
	mark("Interior",Vector3(1.04,.034,-1.69))
	mark("Seedlings",Vector3(-1.205,.034,-1.67))
	mark("Butterflies",Vector3(-1.813,1.658,2.006))
	floorboards(PARTY,RIGHT,REAR,1.92,Color("ab8050"))
	shed()
	greenhouse()
	flush("SeedHouse")
	gutters()
	benches()
	counter()
	flush("PottingBenches",52.)
	plants()
	flush("Marigolds",37.,false)
	watering_can(Vector3(-1.017,.856,1.153))
	signboard()
	flush("GardenEnamel",70.)
	var rake=Rack.new()
	rake.pose=Transform3D(Basis.from_scale(Vector3(.805,.93,.93)),Vector3(.329,.043,.109))
	rake.rack()
	rake.mount(house,"ForksAndRakes",1,27.)
	fixture(Vector3(.16,2.425,1.25),.687)
	fixture(Vector3(.681,2.185,-1.945),.657)
	lamplight("PorchLight",Vector3(.282,2.038,1.71),3.86)
	lamplight("RoomLight",Vector3(-.24,1.94,-1.8),4.51)
	flush("Enamel",45.)
	finish()

func shed():
	# North and west walls, and the wide pass-through to the glasshouse.
	pose=Transform3D(Basis(UP,PI*.5),Vector3(RIGHT,0,REAR*.5))
	window_wall(-REAR,LINTEL,1.06,1.82,1.23,SAND,GREEN,3)
	pose=Transform3D(Basis(UP,PI),Vector3(1.045,0,REAR))
	window_wall(RIGHT-PARTY,2.677,1.28,1.96,.917,SAND,GREEN,4)
	pose=Transform3D(Basis(UP,-PI*.5),Vector3(PARTY,0,-1.67))
	for spec in [[-1.40,1.30],[1.223,.947]]:
		box(Vector3(spec[0],LINTEL*.5,0),Vector3(spec[1],LINTEL,.165),SAND,LIME)
		block(Vector3(spec[0],LINTEL*.5,0),Vector3(spec[1],LINTEL,.176))
	for x in [-.745,.748]: box(Vector3(x,1.15,0),Vector3(.093,2.3,.224),GREEN,MILL)
	box(Vector3(0,2.48,0),Vector3(1.562,.444,.182),GREEN,MILL)
	pose=Transform3D.IDENTITY
	# A weatherboard tool wall backs the serving bay. No door leaf in the entry.
	box(Vector3(.33,1.466,0),Vector3(1.54,2.932,.158),SAND,LIME)
	planks(.075,2.635,-.404,1.084,.105,Color("e7d19b"))
	block(Vector3(.33,1.441,0),Vector3(1.552,2.882,.212))
	for x in [1.094,2.39]: box(Vector3(x,1.266,0),Vector3(.103,2.532,.249),GREEN,MILL)
	box(Vector3(1.747,2.643,0),Vector3(1.352,.561,.173),SAND,LIME)
	box(Vector3(1.747,2.359,0),Vector3(1.485,.098,.221),GREEN,MILL)
	for x in [-.345,2.436]:
		pier(x,1.709,3.11,GREEN)
		var side=1. if x<0 else -1.
		brace(Vector3(x,2.014,1.698),Vector3(x+.648*side,2.653,1.698),.073,.09,GREEN)
		box(Vector3(x,2.948,.886),Vector3(.154,.264,2.09),GREEN,MILL,Basis(X,-FALL))
	# Wedge-shaped heads close both long walls against the pitched roof.
	for x in [PARTY,RIGHT]:
		box(Vector3(x,2.687,REAR*.5),Vector3(.183,.347,-REAR),GREEN,MILL,Basis(X,-FALL))
	box(Vector3(1.049,2.731,1.709),Vector3(2.974,.207,.153),GREEN,MILL)
	box(Vector3(1.049,3.025,1.709),Vector3(2.974,.202,.16),GREEN,MILL)
	for x in [.06,1.998]: box(Vector3(x,2.88,1.709),Vector3(.122,.26,.105),ELM,MILL)
	for i in 2:
		box(Vector3(2.436,.145+i*.655,.864),Vector3(.128,.07,1.679),ELM,MILL)
	for i in 9: box(Vector3(2.436,.466,.16+.169*i),Vector3(.042,.621,.045),GREEN,MILL)
	block(Vector3(2.436,.46,.846),Vector3(.149,.92,1.687))
	# Standing seams and rolled edges follow the actual fall, including the
	# undersheet and roof collision. The shed drains away from the queue.
	var fall=Basis(X,-FALL)
	pose=Transform3D(fall,Vector3(1.184,2.973,-.933))
	box(Vector3.ZERO,Vector3(3.299,.117,6.184),GREEN,SEAM)
	block(Vector3.ZERO,Vector3(3.299,.117,6.184))
	for k in 12: box(Vector3(-1.638+.298*k,.073,0),Vector3(.028,.052,6.213),JADEITE,SEAM)
	for k in range(6): box(Vector3(-1.453+.58*k,-.109,0),Vector3(.073,.116,6.132),ELM,MILL)
	for z in [-3.102,3.102]:
		box(Vector3(0,-.037,z),Vector3(3.351,.235,.09),GREEN,MILL)
		box(Vector3(0,.008,z),Vector3(3.393,.046,.112),HONEY,SEAM)
	for x in [-1.644,1.644]:
		box(Vector3(x,-.071,0),Vector3(.115,.193,6.149),DARK,MILL)
	pose=Transform3D.IDENTITY

func light_wall(w: float,n: int):
	box(Vector3(0,.294,0),Vector3(w,.588,.185),Color.WHITE,BRICK)
	box(Vector3(0,.604,0),Vector3(w+.045,.079,.242),COPING,LIME)
	sash(0,.642,w,BED-.642,0,n,GREEN,.437)
	box(Vector3(0,BED,0),Vector3(w+.105,.099,.138),DARK,SEAM)
	for side in [-1.,1.]:
		box(Vector3((w*.5-.052)*side,BED*.5,0),Vector3(.102,BED,.135),GREEN,MILL)
	block(Vector3(0,BED*.5,0),Vector3(w,BED,.185))

func greenhouse():
	var w=PARTY-LEFT
	var half_depth=(FRONT-REAR)*.5
	var mid_z=FRONT-half_depth
	pose=Transform3D(Basis(UP,-PI*.5),Vector3(LEFT,0,mid_z))
	light_wall(half_depth*2.,7)
	pose=Transform3D.IDENTITY
	box(Vector3(MID,.003,mid_z),Vector3(w,.021,half_depth*2),Color("b69577"),LIME)
	for side in [1.,-1.]:
		pose=Transform3D(Basis(UP,0. if side>0 else PI),Vector3(MID,0,FRONT if side>0 else REAR))
		light_wall(w,4)
		# A fanlight with radial muntins. Set the triangular glass in the
		# glazing batch, never an opaque wall behind the pane.
		var crown=Vector3(0,APEX,0)
		var bottom=UP*BED
		for s in [-1.,1.]:
			var foot=bottom+X*(w*.5*s)
			brace(foot,crown,.089,.124,GREEN)
			for i in [1.,2.]: brace(bottom,foot.lerp(crown,i/3.),.032,.043,GREEN)
			var points=PackedVector3Array()
			for i in 13:
				var a=i*PI/24.
				points.append(Vector3(.555*sin(a)*s,BED+.555*cos(a),.044))
			sweep(points,.022,ELM,MILL)
		box(Vector3(0,(APEX+BED)*.5,0),Vector3(.049,APEX-BED,.075),GREEN,SEAM)
		glass.append([pose*Transform3D(Basis.IDENTITY,UP*((APEX+BED)*.5)),w,APEX-BED,true])
	pose=Transform3D.IDENTITY
	# Continuous patent glazing, zinc astragals at each bay and ridge finials.
	var angle=atan2(APEX-BED,w*.5)
	var length=Vector2(w*.5,APEX-BED).length()
	for side in [-1.,1.]:
		pose=Transform3D(Basis(Z,-angle*side),Vector3(MID,APEX,mid_z))
		var at=Vector3((length+.068)*.5*side,0,0)
		glass.append([pose*Transform3D(FACE,at),length+.075,half_depth*2+.209])
		block(at,Vector3(length+.066,.081,half_depth*2+.187))
		# The outer eave overhangs the gutter, the inner one stops inside the
		# party wall instead of putting the rafter ends through the plaster.
		var cut=.142 if side>0 else 0.
		for i in 8:
			box(Vector3(at.x-cut*.5,.008,half_depth*(i/3.5-1.)),Vector3(length+.198-cut,.073,.064),GREEN,SEAM)
		for t in [.58,1.01]:
			box(Vector3(length*t*side,0,0),Vector3(.064,.082,half_depth*2+.186),DARK,SEAM)
		for z in [-half_depth-.114,half_depth+.114]:
			box(Vector3(at.x-cut*.5,.019,z),Vector3(length+.218-cut,.116,.093),JADEITE,SEAM)
	pose=Transform3D.IDENTITY
	rod(Vector3(MID,APEX,REAR-.18),Vector3(MID,APEX,FRONT+.18),.079,GREEN,SEAM,12)
	for z in [REAR-.105,FRONT+.104]:
		turn(Vector3(MID,APEX,z),[Vector2(.061,0),Vector2(.078,.086),Vector2(.038,.112),Vector2(.074,.156),Vector2(.043,.216),Vector2(0,.32)],SUN,RUBBED,14)

func gutters():
	var end=Vector3(LEFT-.09,BED-.084,FRONT-.044)
	rod(end,Vector3(end.x,end.y,REAR-.092),.057,DARK,SEAM,14)
	sweep(PackedVector3Array([end,end-UP*.133,end+Vector3(-.101,-.227,0),end+Vector3(-.101,-1.284,0),end+Vector3(-.247,-1.376,0),end+Vector3(-.247,-1.583,0)]),.041,GREEN,SEAM,10)
	var base=Vector3(LEFT-.428,0,.225)
	turn(base,[Vector2(.278,0),Vector2(.314,.08),Vector2(.344,.477),Vector2(.322,.864),Vector2(.329,.918),Vector2(.302,.934),Vector2(.295,.812),Vector2(0,.812)],Color("5c8076"),SEAM,28)
	for y in [.134,.77,.917]:
		turn(base,[Vector2(.323,y-.018),Vector2(.341,y-.012),Vector2(.339,y+.011),Vector2(.32,y+.014)],SLATE,SEAM,28)
	rod(base+UP*.814,base+UP*.818,.283,Color("426765"),RUBBED,24)
	block(base+UP*.47,Vector3(.679,.94,.694))
	# The hose bracket is fixed outside the west wall.
	var reel=Rack.new()
	reel.pose=Transform3D(Basis(UP,PI),Vector3(.872,0,REAR-.099))
	reel.reel(0,1.14,.326,4)
	reel.mount(house,"Hose",1,26.)

func bench(at: Vector3,w: float,d: float,height: float):
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var leg=at+Vector3(x*(w*.5-.065),height*.5,z*(d*.5-.065))
			box(leg,Vector3(.063,height,.063),GREEN,MILL)
	for z in [d*.5-.07,-d*.5+.07]:
		box(at+Vector3(0,height-.09,z),Vector3(w-.107,.11,.061),GREEN,MILL)
	for j in 4:
		box(at+Vector3(0,height-.022,(j-1.5)*d*.25),Vector3(w,.044,d*.25-.006),HONEY,MILL)
	box(at+UP*.197,Vector3(w-.16,.034,d-.089),ELM,MILL)
	block(at+UP*(height*.5),Vector3(w,height,d))

func benches():
	bench(Vector3(MID,0,1.),2.06,.675,.856)
	bench(Vector3(MID,0,-3.27),2.06,.582,.87)
	bench(Vector3(1.073,0,-3.263),2.58,.651,.861)
	pose=Transform3D(Basis(UP,PI*.5),Vector3(-2.297,0,-1.257))
	bench(Vector3.ZERO,3.125,.549,.731)
	box(Vector3(0,SHELF,0),Vector3(3.179,.039,.385),HONEY,MILL)
	for x in [-1.44,0.,1.44]:
		rod(Vector3(x,.708,-.172),Vector3(x,SHELF+.018,-.172),.018,GREEN,SEAM)
		rod(Vector3(x,SHELF-.217,-.172),Vector3(x,SHELF-.014,.109),.012,GREEN,SEAM)
	pose=Transform3D.IDENTITY
	# Terracotta stacks, held just above the damp floor.
	for i in 5:
		for j in (1+i%3): pot(Vector3(-2.228+.318*i,.214+.053*j,1.),.119,false)
	for i in 2:
		for j in (3-i): pot(Vector3(.232+.407*i,.861+.063*j,-3.341),.171,false)
	seed_tray(Vector3(1.518,.861,-3.235))
	# Newspaper-wrapped bundles of potting soil on the dry bottom shelf.
	for i in 3:
		var p=Vector3(.306+.734*i,.322,-3.256)
		var rot=Basis(UP,.067*(i-1))
		for j in (2 if i==1 else 1):
			var center=p+UP*(j*.219)
			soft(center,Vector3(.627,.213,.471),.085,WASH_BAG,FIBRE,rot,.048)
			for side in [-1,1]:
				soft(center+rot*X*(side*.158),Vector3(.056,.22,.483),.026,GREEN,FIBRE,rot,.035)
	for j in 2:
		var p=Vector3(-.374,0,.345+j*.624)
		box(p+UP*.376,Vector3(.117,.752,.114),GREEN,MILL)

func seed_tray(at: Vector3):
	# Cotyledons, seedling labels and a half-sown row on the dry bench.
	box(at+UP*.042,Vector3(.987,.084,.452),DARK,MILL)
	box(at+UP*.087,Vector3(.949,.009,.413),Color("533e2c"),CLAY)
	for col in 7:
		var row=at+X*(col-3)*.135
		if col%3==0:
			box(row+Vector3(0,.154,-.178),Vector3(.023,.145,.009),CREAM,MILL)
			box(row+Vector3(0,.211,-.173),Vector3(.081,.04,.007),BLOOM[col%5],PAINT)
		for i in 3:
			var base=row+Vector3(0,.091,(i-1)*.125)
			if i==2 and col>3: break
			var tip=base+UP*(.018+.018*((i*4+col)%4))
			rod(base,tip,.003,JADEITE,LEAF,5)
			for side in [0.,PI]: leaf(tip,side+col*.871+i,.046,.024,.016,LEAVES[(i+col)%5])

func counter():
	desk(.304,1.53,1.196,GREEN)
	var mat=Vector3(1.746,.024,.381)
	box(mat,Vector3(.976,.012,.624),DARK,FIBRE)
	box(mat+UP*.007,Vector3(.902,.005,.55),Color("d4a269"),FIBRE)
	for z in [-.192,-.172,.172,.192]: box(mat+Vector3(0,.011,z),Vector3(.907,.004,.009),GREEN,FIBRE)
	casting(Vector3(.292,.607,1.535),Vector3(.53,.154,.024),.023,RUBBED,CREAM)
	letters("WorkPlate",Vector3(.292,.607,1.552),"公 园 维 护",.077,DARK)
	var p=Vector3(.727,.952,1.213)
	for i in 4:
		var rot=Basis(UP,-.13+i*.084)
		box(p+UP*(.02+i*.042),Vector3(.286,.033,.273),WASH_BAG,FIBRE,rot)
		box(p+UP*(.04+i*.042),Vector3(.291,.005,.281),GREEN,PAINT,rot)
	var stem=p+Vector3(.006,.172,.002)
	turn(stem,[Vector2(.04,0),Vector2(.044,.013),Vector2(.049,.102),Vector2(.043,.11),Vector2(.038,.104),Vector2(.034,.073),Vector2(0,.073)],CREAM,RUBBED,18)
	sweep(PackedVector3Array([stem+Vector3(.04,.086,0),stem+Vector3(.075,.073,0),stem+Vector3(.073,.034,0),stem+Vector3(.038,.024,0)]),.007,CREAM,RUBBED)

func pot(at: Vector3,r: float,full: bool) -> Vector3:
	var color=Color("cb6c4c").darkened(rng.randf_range(.0,.21))
	var profile=[Vector2(.602,0),Vector2(.926,1.04),Vector2(1.,1.053),Vector2(1.,1.299),Vector2(.865,1.33),Vector2(.8,.942),Vector2(.607,.19),Vector2(0,.19)]
	for i in profile.size(): profile[i]*=r
	turn(at,profile,color,CLAY,14)
	if full: rod(at+UP*r,at+UP*r*1.19,.859*r,Color("3c3225"),CLAY,14)
	return at+UP*r*1.19

func leaf(at: Vector3,angle: float,span: float,rise: float,width: float,color: Color):
	# Two folded, bowed halves share the midrib. Darken the throat instead of
	# stacking crossed cards in the greenhouse.
	var ray=Vector3(cos(angle),0,sin(angle))
	var lateral=ray.cross(UP)
	use(LEAF)
	var base=count
	var bend=span*.434+absf(rise)*.128
	for j in 5:
		var t=.25*j
		var center=at+ray*span*t+UP*(rise*t+sin(PI*t)*bend)
		var normal=(UP*span-ray*(rise+cos(PI*t)*PI*bend)).normalized()
		var dye=color.darkened(.48*(1.-t)*(1.-t))
		if j==0 or j==4:
			point(center,normal,dye)
		else:
			var w=width*sin(t*PI)*1.28
			point(center-lateral*w,normal-lateral*.22,dye)
			point(center+normal*w*.25,normal,dye.lightened(.143))
			point(center+lateral*w,normal+lateral*.22,dye)
	for i in 2:
		tri(base,base+1+i,base+2+i)
		for r in [1,4]:
			var p=base+r+i
			tri(p,p+3,p+1); tri(p+1,p+3,p+4)
		tri(base+7+i,base+10,base+8+i)

func daisy(at: Vector3,axis: Vector3,r: float,tint: Color):
	var side=axis.cross(X).normalized()
	var ortho=axis.cross(side).normalized()
	for i in 9:
		var a=TAU*i/9.
		var v=side*cos(a)+ortho*sin(a)
		var tangent=axis.cross(v)
		var tip=at+v*r+axis*r*.317
		var shoulder=at+v*r*.692+axis*r*.108
		var offset=tangent*r*.229
		var outer=offset*.62
		use(LEAF)
		var first=count
		for p in [at,shoulder+offset,tip+outer,tip-outer,shoulder-offset]: point(p,axis,tint)
		tri(first,first+1,first+4)
		tri(first+4,first+1,first+2); tri(first+4,first+2,first+3)
	rod(at,at+axis*r*.239,r*.289,Color("ed9422"),LEAF,8)

func plant(base: Vector3,r: float,height: float,flower: int=-1):
	var root=pot(base,r,true)
	var hue=LEAVES[rng.randi_range(0,LEAVES.size()-1)]
	for j in 15:
		var t=j/15.
		var rise=height*(-.095+t)*rng.randf_range(.82,1.03)
		var spread=r*(1.485-t*.86)*rng.randf_range(.73,1.2)
		leaf(root,2.4*j+rng.randf_range(-.4,.4),spread,rise,spread*.266,hue)
	if flower<0: return
	for j in 5:
		var ray=Vector3(cos(2.4*j),0,sin(2.4*j))
		var tip=root+UP*height*rng.randf_range(.859,1.24)+ray*r*rng.randf_range(.408,1.126)
		rod(root,tip,.0035,hue,LEAF,5)
		daisy(tip,(ray+UP*.642).normalized(),rng.randf_range(.32,.55)*r,BLOOM[flower])

func plants():
	for i in 8:
		# Short varieties below: leave room for a full flower above the stem.
		plant(Vector3(-2.231,.731,-2.62+i*.38),.137,rng.randf_range(.234,.341),i%4)
		plant(Vector3(-2.273,SHELF+.0195,-2.62+i*.395),.103,rng.randf_range(.14,.483),(i+1)%4)
	for i in 5:
		plant(Vector3(-2.308+i*.403,.87,-3.242),.142,.57+(i%3)*.203)
	for i in 4:
		plant(Vector3(-2.422+i*.335,.86,1.121),.123,.245+i%2*.098,(i+1)%5)
		var tab=Vector3(-2.43+i*.335,.893,1.318)
		rod(tab-UP*.052,tab+UP*.067,.007,COPING,MILL,6)
		box(tab+UP*.069,Vector3(.143,.072,.012),CREAM,RUBBED)
		letters("PotTag"+str(i),tab+Vector3(0,.069,.008),["金盏菊","百日草","白晶菊","波斯菊"][i],.034,DARK)
	for i in 5:
		plant(Vector3(-2.392+i*.371,.86,.796),.106,rng.randf_range(.48,.734))
	for i in 2:
		plant(Vector3(-1.587+.524*i,.022,.191),.206,.76+i*.325,i)
	block(Vector3(-1.31,.442,.19),Vector3(1.286,.883,.51))
	# Three overgrown baskets fall in different arcs from roof hooks.
	var bay=(FRONT-REAR)/7.
	for spec in [Vector3(-1.676,1.934,FRONT-bay),Vector3(-1.354,2.186,REAR+bay),Vector3(2.051,1.901,-2.887)]:
		var top=spec+UP*(2.587-spec.y)
		for j in 3:
			var at=spec+Vector3(cos(j*TAU/3.)*.18,.204,sin(j*TAU/3.)*.18)
			rod(at,top,.005,SLATE,SEAM,6)
		var hook=2.69 if spec.x>0 else APEX-absf(spec.x-MID)*(APEX-BED)/(MID-LEFT)
		rod(top,Vector3(spec.x,hook,spec.z),.009,SLATE,SEAM,6)
		plant(spec,.178,.174,2)
		for k in 7:
			var d=Vector3(cos(k*.9),0,sin(k*.9))
			var lead=spec+UP*.208
			for j in 6+k%3:
				var at=spec+d*(.221+.023*sin(float(j)))+UP*(.247-.094*j)
				rod(lead,at,.004,GREEN,LEAF,5)
				leaf(at,k*.9+(-.84 if j%2 else .74),.097,-.083,.049,LEAVES[j%4])
				lead=at

func watering_can(at: Vector3):
	turn(at,[Vector2(.141,0),Vector2(.148,.016),Vector2(.142,.249),Vector2(.154,.273),Vector2(.107,.284),Vector2(.095,.255),Vector2(0,.243)],JADEITE,RUBBED,22)
	for y in [.025,.235]: rod(at+UP*y,at+UP*(y+.01),.155,CREAM,RUBBED,22)
	var handle=PackedVector3Array()
	for i in 14:
		var a=PI*i/13.
		handle.append(at+Vector3(.13*cos(a),.265+.186*sin(a),0))
	sweep(handle,.013,JADEITE,RUBBED,10)
	var tip=at+Vector3(-.423,.373,0)
	rod(at+Vector3(-.098,.055,0),tip,.026,GREEN,RUBBED,12)
	var n=Vector3(-.83,.56,0)
	rod(tip,tip+n*.08,.058,SUN,RUBBED,15)
	for i in 9:
		var a=TAU*i/9.
		var p=tip+n*.075+(.033*sin(a))*Z+(.033*cos(a))*n.cross(Z)
		rod(p,p+n*.007,.006,SLATE,RUBBED,6)

func signboard():
	tablet(Vector3(1.04,2.751,1.932),2.31,DARK,"园 艺 值 班 室")
	# Gold seedling pinned to the fanlight.
	var seal=Vector3(MID,2.793,FRONT+.124)
	rod(seal-Z*.11,seal,.283,GREEN,RUBBED,36)
	rod(seal,seal+Z*.024,.254,SUN,RUBBED,36)
	rod(seal+Z*.024,seal+Z*.037,.234,GREEN,RUBBED,36)
	rod(seal+Vector3(0,-.159,.047),seal+Vector3(0,.027,.047),.012,SUN,RUBBED,8)
	for s in [-1.,1.]:
		var stem=seal+Vector3(0,-.032+s*.047,.048)
		var extent=Vector3(.163*s,.12,0)
		var across=Z.cross(extent).normalized()
		var midrib=PackedVector3Array()
		use(RUBBED)
		for j in 13:
			var t=j/12.
			var mid=stem+extent*t+UP*.027*sin(PI*t)
			var span=across*.061*sin(PI*t)
			var k=count
			point(mid-span,Z,CREAM); point(mid+span,Z,CREAM)
			if j:
				tri(k-2,k-1,k); tri(k,k-1,k+1)
			if j<10: midrib.append(mid+Z*.002)
		sweep(midrib,.005,GREEN,RUBBED,6)
