extends "res://scripts/campaign/lost_architecture.gd"
## A straight with a quarter-turn on its far end. Alternate hands rather
## than piling all the blocks into a circle. A signed distance maps to one
## frame for the paving, awnings, traveller and arriving bus.
const Flats=preload("res://scripts/campaign/walkup_shell.gd")
const STRAIGHT=20.
const RADIUS=(Path.BLOCK-STRAIGHT)/(PI*.5)
const RUNOUT=STRAIGHT+RADIUS
const KERB=2.19
const WALL_X=5.54
const TREAD=.084
const ARC_STEPS=24
const SOIL=Color("473f35")
const LEAD=Color("586361")
const IVY=Color("38605a")
const TUBE=Color("ffe2b6")
const LANTERN=Vector3(-.69,5.12,-8.92)
const TREE=Vector3(3.34,0.,-14.18)
const LEAVES=preload("res://assets/huaiyin-v6-tree-canopy-lod.res")

static func start(index: int) -> Transform3D:
	var origin=Vector3(1,0,-1)*(STRAIGHT+2.*RADIUS)*floorf(index*.5)
	if posmod(index,2)==0: return Transform3D(Basis.IDENTITY,origin)
	return Transform3D(Basis(Vector3.UP,-PI*.5),origin+Vector3(RADIUS,0.,-RUNOUT))

static func curve(hand: int,metres: float) -> Transform3D:
	if metres<=STRAIGHT: return Transform3D(Basis.IDENTITY,Vector3.FORWARD*metres)
	var angle=(metres-STRAIGHT)/RADIUS
	var inside=hand*RADIUS
	return Transform3D(Basis(Vector3.UP,-hand*angle),Vector3(inside*(1.-cos(angle)),0.,-STRAIGHT-RADIUS*sin(angle)))

static func track(index: int,metres: float) -> Transform3D:
	var advance=floori(metres/Path.BLOCK)
	index+=advance
	return start(index)*curve(1 if posmod(index,2)==0 else -1,metres-advance*Path.BLOCK)

static func paving(hand: int,weather: ShaderMaterial) -> ArrayMesh:
	var strip=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip.set_material(weather)
	for i in range(-1,ARC_STEPS+1):
		var at=0. if i==-1 else lerpf(STRAIGHT,Path.BLOCK,float(i)/ARC_STEPS)
		var frame=curve(hand,at)
		for x in [-KERB,KERB]:
			strip.set_normal(Vector3.UP)
			strip.set_uv(Vector2(x,at))
			strip.add_vertex(frame*Vector3(x,0.,0.))
		if i>=0:
			for j in [0,2,1,1,2,3]: strip.add_index(2*i+j)
	return strip.commit()

## Reuse the district's actual casements, laundry, verandas and stairwells.
## The near faces project over the pavement; the corner closes the view.
static func tenement(side: int,hand: int) -> ArrayMesh:
	var flats=Flats.new()
	flats.floors=5 if side>0 else 4
	flats.eaves=flats.floors*3.
	var width=RADIUS-side*hand*WALL_X
	var bays=7 if width>RADIUS else 2
	var corners=[Vector2(side*WALL_X,0.)]
	for i in bays+1:
		var angle=PI*.5*i/bays
		corners.append(Vector2(hand*(RADIUS-width*cos(angle)),-STRAIGHT-width*sin(angle)))
	if side>0: corners.reverse()
	flats.corners=corners
	flats.tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long_side=bays if side>0 else 0
	for edge in bays+1:
		var layout="gwbwbk" if side>0 else "kbwgww"
		if edge!=long_side: layout=["s","k","w","g","w","k","p"][edge%7] if bays>2 else "p"
		flats.elevation(edge,layout)
	var face=ShaderMaterial.new()
	face.shader=preload("res://shaders/lost_walkup.gdshader")
	face.set_shader_parameter("parcel_origin",Vector2.ZERO if hand>0 else Vector2(RADIUS,-RUNOUT))
	face.set_shader_parameter("sheet",Flats.TILE if side>0 else Flats.BRICK)
	face.set_shader_parameter("brick",side<0)
	face.set_shader_parameter("roof_height",flats.eaves)
	face.set_shader_parameter("lit_fraction",.151)
	face.set_shader_parameter("wetness",.72)
	flats.tool.set_material(face)
	return flats.tool.commit()

func flagstones():
	for side in [-1,1]:
		for j in 10:
			var z=-1.-j*2.
			box(Vector3(side*3.89,-.05,z),Vector3(3.4,.265,1.993),Color("a0a199").darkened(.045*posmod(j*3,4)),WET)
			box(Vector3(side*2.256,.034,z),Vector3(.174,.143,1.989),Color("c7bdab"),WET)
			if j not in ([1,5,8] if side>0 else [2,6]): continue
			var drain=Vector3(side*2.049,.005,z-.22)
			box(drain,Vector3(.249,.009,.784),SOOT)
			for bar in 12:
				box(drain+Vector3(0,.007,.062*bar-.343),Vector3(.243,.015,.024),LEAD,METAL)
		# Narrow cast-iron covers and two cold downpipes wrapping the eaves.
		for z in [-.127,-3.32,-16.63]:
			var base=Vector3(side*5.406,TREAD,z)
			rod(base,base+Vector3.UP*12.32,.069,LEAD)
			for j in 5:
				var collar=base+Vector3.UP*(.33+2.88*j)
				rod(collar,collar+Vector3.UP*.087,.094,STEEL)
	# Worn tactile paving, laid in front of the opening, not a floating arrow.
	for i in 12:
		var x=Vector3(2.60,TREAD,Z+(i-5.5)*.34)
		box(x,Vector3(.342,.014,.334),Color("a58140"),WET)
		for k in 4: box(x+Vector3((k-1.5)*.067,.011,0.),Vector3(.034,.012,.243),Color("caa255"),WET)

func bend(hand: int):
	# Mitred low curb. The sidewalk fans out to meet the return of the flats.
	for side in [-1,1]:
		for i in ARC_STEPS:
			var at=STRAIGHT+(Path.BLOCK-STRAIGHT)*(i+.5)/ARC_STEPS
			pose=curve(hand,at)
			var depth=(RADIUS-side*hand*KERB)*2.*tan(PI*.25/ARC_STEPS)
			box(Vector3(side*(KERB+.087),.034,0.),Vector3(.18,.143,depth+.013),Color("b2b3a3"),WET)
			# The outer corners of the slabs follow the same arc, with no
			# stacked coplanar triangles on the inside of the curve.
			use(WET)
			var k=count
			var tint=Color("93968d").darkened(.032*(i%3))
			for d in [KERB+.12,WALL_X+.19]:
				var half=(RADIUS-side*hand*d)*tan(PI*.25/ARC_STEPS)
				for z in [-half,half]: point(Vector3(side*d,TREAD,z),Vector3.UP,tint)
			if side>0:
				tri(k,k+2,k+1); tri(k+1,k+2,k+3)
			else:
				tri(k,k+1,k+2); tri(k+1,k+3,k+2)
	# A recessed service crossing: a recognisable interruption in the light
	# between the two sightings. Even the high mirrors pass under the pipes.
	pose=curve(hand,STRAIGHT+6.)
	for side in [-1,1]:
		var foot=Vector3(3.87*side,0.,0.)
		box(foot+Vector3.UP*2.37,Vector3(.59,4.79,1.66),Color("7a7770"),WALL)
		box(foot+Vector3.UP*.58,Vector3(.69,1.16,1.79),Color("42473e"),WET)
		box(foot+Vector3.UP*4.242,Vector3(.868,.418,1.94),ASH,WALL)
		# Paired hazard plates on BOTH approaches. The skew stripes are
		# inset far enough to stay out of the pedestrian and vehicle lanes.
		for end in [-1,1]:
			var pad=foot+Vector3(0,1.044,end*.928)
			box(pad,Vector3(.592,1.65,.071),SOOT,PAINT)
			for i in 5:
				box(pad+Vector3(0,-.583+i*.291,end*.049),Vector3(.549,.133,.036),Color("d9a339"),METAL,Basis(Vector3.BACK,side*.44))
			var cable=foot+Vector3(side*.269,1.923,end*.889)
			rod(cable,cable+Vector3.UP*2.24,.029,STEEL)
			box(cable+Vector3.UP*.476,Vector3(.263,.354,.138),LEAD,METAL)
		var out=Vector3(side*.72,4.277,0.)
		rod(foot+Vector3.UP*2.998,foot+out,.102,LEAD,METAL,8)
	box(Vector3(0,4.933,0),Vector3(8.63,.772,1.874),Color("555f60"),WALL)
	for z in [-.964,.964]:
		box(Vector3(0,4.823,z),Vector3(8.94,.773,.169),Color("34504d"),METAL)
		for y in [4.481,5.171]:
			box(Vector3(0,y,z),Vector3(9.086,.076,.403),LEAD,METAL)
		for i in 13:
			var x=(i-6)*.667
			box(Vector3(x,4.823,z),Vector3(.056,.688,.289),STEEL,METAL)
		var outside=signf(z)
		var rim=Vector3(0.,4.808,z+outside*.183)
		rod(rim-Vector3.BACK*.03,rim+Vector3.BACK*.03,.366,Color("b5422c"),LIT,32)
		rod(rim-Vector3.BACK*.039,rim+Vector3.BACK*.039,.29,Color("dfd2ad"),LIT,32)
		for side in [-1,1]:
			box(rim+Vector3(side*1.889,-.134,0),Vector3(2.651,.134,.065),SOOT,METAL)
			for i in 4:
				box(rim+Vector3(side*(.857+i*.686),-.134,outside*.046),Vector3(.271,.089,.037),Color("d9a562"),LIT)
			var a=Vector3(4.31*side,4.79,z)
			var wires=PackedVector3Array()
			for i in 11:
				var t=.1*i
				wires.append(a+Vector3(1.484*side*t,t*(2.76*t-2.459),outside*.32*t))
			sweep(wires,.044,SOOT,METAL,6)
	for z in [-.476,.41]:
		rod(Vector3(-5.92,5.708,z),Vector3(5.92,5.708,z),.236,RUST,METAL,16)
		for x in [-4.08,-2.67,-.41,2.34,3.94]:
			box(Vector3(x+.067,5.437,z),Vector3(.187,.25,.49),LEAD,METAL)
			rod(Vector3(x,5.708,z),Vector3(x+.143,5.708,z),.269,STEEL)
	# Paired fluorescent strips recessed between the girders.
	for x in [-1.24,1.24]:
		box(Vector3(x,4.501,0.),Vector3(.288,.161,1.455),SOOT,METAL)
		for s in [-1,1]:
			var tube=Vector3(x+.08*s,4.393,0.)
			rod(tube+Vector3.BACK*.649,tube-Vector3.BACK*.649,.038,Color("b4f6eb"),LIT)
	pose=Transform3D.IDENTITY

static func clearance(kit,cell,hand: int):
	var frame=curve(hand,STRAIGHT+6.)
	for end in [-1,1]:
		var signpost=kit.print_on(cell,frame*Vector3(0,4.81,1.209*end),"4.2m",.192,SOOT)
		signpost.rotation.y=frame.basis.get_euler().y+(0. if end>0 else PI)
		signpost.visibility_range_end=23.

func pole():
	var mast=Vector3(-2.894,0.,LANTERN.z)
	rod(mast,mast+Vector3.UP*6.92,.094,STEEL)
	rod(mast,mast+Vector3.UP*1.13,.132,JADE)
	for y in [.15,.947,1.12,3.78,4.66,6.38]:
		rod(mast+Vector3.UP*y,mast+Vector3.UP*(y+.102),.145,ASH)
	for i in 2:
		var y=6.34+.27*i
		box(mast+Vector3.UP*y,Vector3(1.87,.087,.079),SOOT,WOOD)
		for x in [-.79,.04,.78]:
			var bell=mast+Vector3(x,y,0.)
			rod(bell,bell+Vector3.UP*.224,.043,BONE,GLAZE)
			rod(bell+Vector3.UP*.13,bell+Vector3.UP*.185,.076,BONE,GLAZE)
	var elbow=PackedVector3Array()
	for i in 10:
		var angle=PI*.5*i/9.
		elbow.append(mast+Vector3(.925*(1.-cos(angle)),4.375+.925*sin(angle),0.))
	elbow.append(LANTERN+Vector3.UP*.18)
	sweep(elbow,.049,STEEL)
	rod(mast+Vector3.UP*3.83,LANTERN+Vector3(-.56,.18,0.),.026,LEAD)
	soft(LANTERN+Vector3.UP*.131,Vector3(.967,.187,.431),.191,LEAD,METAL)
	soft(LANTERN,Vector3(.818,.105,.362),.16,TUBE,LIT)
	for i in 5:
		var a=mast+Vector3((i%3-1)*.76,6.51+.066*i,0.)
		var cable=PackedVector3Array()
		for j in 19:
			var t=j/18.
			var pin=Vector3(5.56 if i<2 else -5.53,6.36+.26*i,-1.14 if i<2 else -19.72)
			cable.append(a.lerp(pin,t)+Vector3.DOWN*(3.8+.7*(i%3))*t*(1.-t))
		sweep(cable,.012 if i<3 else .019,SOOT,METAL,5)

func tree():
	var limb=TREE+Vector3(-.092,2.68,.08)
	rod(TREE,limb,.164,SOIL,WOOD,11)
	rod(TREE,TREE+Vector3(-.044,1.19,.038),.171,Color("d3d3c0"),WALL)
	for i in 6:
		var branch=Vector3(cos(i*2.38),.96+.25*(i%3),sin(i*2.38))
		var fork=limb+branch*1.02
		rod(limb,fork,.097,SOIL,WOOD,7)
		rod(fork,fork+branch*1.1+Vector3.UP*.53,.057,SOIL,WOOD,7)
		rod(fork,fork+Vector3.UP*1.71,.043,SOIL,WOOD,6)
	var bed=TREE+Vector3.UP*.132
	box(bed,Vector3(1.42,.116,1.47),SOOT,WET)
	for side in [-1,1]:
		box(bed+Vector3(side*.71,0,0),Vector3(.115,.192,1.68),BONE,WET)
		box(bed+Vector3(0,0,side*.771),Vector3(1.324,.192,.129),BONE,WET)

func shop():
	# The same laundry from the neighbourhood, long closed. A bicycle and
	# a slice of light under the shutter fix the scale of the empty street.
	pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-5.39,0.,-6.58))
	box(Vector3(0,1.76,.21),Vector3(6.38,3.42,.5),Color("646a62"),WALL)
	box(Vector3(0,1.74,.47),Vector3(5.85,3.28,.076),SOOT)
	for s in [-1,1]:
		box(Vector3(2.94*s,1.74,.44),Vector3(.173,3.25,.352),IVY,METAL)
		box(Vector3(2.35*s,1.87,1.167),Vector3(.043,1.12,.045),LEAD,METAL,Basis(Vector3.RIGHT,.93))
		box(Vector3(1.533*s,1.34,.514),Vector3(2.69,2.31,.081),Color("7d8980"),METAL)
		for k in 18:
			box(Vector3(1.533*s,.216+k*.13,.553),Vector3(2.69,.028,.043),LEAD,METAL)
		box(Vector3(1.533*s,.148,.541),Vector3(2.62,.07,.015),Color("61877e"),LIT)
	box(Vector3(0,2.941,.578),Vector3(3.413,.997,.184),SOOT,METAL)
	box(Vector3(0,2.465,1.052),Vector3(6.487,.086,1.2),IVY,METAL,Basis(Vector3.RIGHT,.177))
	box(Vector3(0,2.287,1.645),Vector3(6.5,.196,.062),JADE,METAL)
	for i in 30: box(Vector3(-3.147+i*.217,2.508,1.052),Vector3(.018,.038,1.197),LEAD,METAL,Basis(Vector3.RIGHT,.177))
	pose=pose*Transform3D(Basis(Vector3.UP,-.124),Vector3(-.24,TREAD,1.08))
	for s in [-1,1]:
		var hub=Vector3(s*.543,.337,0.)
		var rim=PackedVector3Array()
		for i in 25:
			var radial=Vector3(cos(TAU*i/24.),sin(TAU*i/24.),0.)
			rim.append(hub+radial*.317)
			if i%2==0: rod(hub,hub+radial*.322,.0042,STEEL,METAL,4)
		sweep(rim,.029,SOOT,PAINT)
	var crank=Vector3(-.081,.317,0)
	var saddle=Vector3(-.22,.813,0.)
	var fork=Vector3(.376,.779,0.)
	tube([Vector3(-.543,.337,0),crank,fork,saddle,Vector3(-.543,.337,0)],.021,IVY)
	rod(saddle,crank,.024,STEEL)
	rod(fork,Vector3(.543,.337,0),.023,IVY)
	rod(crank,Vector3(-.156,.205,.077),.016,STEEL)
	rod(fork,Vector3(.343,1.003,0.),.019,LEAD)
	rod(crank,crank+Vector3.BACK*.1,.079,ASH,METAL,18)
	rod(crank+Vector3(.021,-.119,.12),crank+Vector3(-.106,.167,.12),.011,STEEL)
	rod(crank+Vector3(-.106,.167,.12),crank+Vector3(-.106,.167,.195),.027,SOOT)
	box(Vector3(.568,.912,0.),Vector3(.259,.052,.33),LEAD,METAL)
	for s in [-1,1]:
		for i in 4:
			box(Vector3(.568,.962+.044*i,s*.166),Vector3(.265,.016,.016),ASH,METAL)
			box(Vector3(.568+s*.132,.962+.044*i,0.),Vector3(.016,.016,.335),ASH,METAL)
		for dx in [-.114,0.,.114]:
			rod(Vector3(.568+dx,.91,s*.165),Vector3(.568+dx,1.123,s*.165),.007,LEAD)
	rod(Vector3(.343,1.003,-.22),Vector3(.343,1.003,.22),.021,STEEL)
	soft(saddle+Vector3.UP*.037,Vector3(.25,.053,.16),.058,SOOT)
	pose=Transform3D.IDENTITY

func gutter():
	# Actual ironwork sits just proud of the wet aggregate.
	var cover=Vector3(-.712,0.,-12.42)
	rod(cover-Vector3.UP*.014,cover+Vector3.UP*.006,.41,SOOT,METAL,32)
	rod(cover,cover+Vector3.UP*.012,.377,LEAD,METAL,32)
	rod(cover,cover+Vector3.UP*.017,.355,Color("444541"),METAL,32)
	for i in 9:
		var x=i*.071-.284
		var width=2.*sqrt(.336*.336-x*x)
		box(cover+Vector3(x,.017,0.),Vector3(.021,.008,width),LEAD,METAL)
	# Drifts of wet sophora leaves. Fixed local scatter so backtracking
	# recognises the same handful trapped in a grille, not camera particles.
	var scatter=RandomNumberGenerator.new()
	scatter.seed=7031
	var ochre=[Color("986025"),Color("c18c31"),Color("69532d"),Color("a88647"),Color("a0521b")]
	use(PAINT)
	for i in 162:
		var side=-1 if i%4==0 else 1
		var road=i%5!=1
		var x=(2.154-pow(scatter.randf(),2.5)*1.87) if road else scatter.randf_range(2.44,3.92)
		var z=scatter.randf_range(-19.31,-.28)
		if i%3==0: z=-14.125+scatter.randf_range(-2.59,2.59)
		if road and x>1.87 and (absf(z+3.22)<.53 or absf(z+11.22)<.51 or absf(z+17.22)<.51): continue
		var centre=Vector3(side*x,.005 if road else TREAD+.006,z)
		var drift=Basis(Vector3.UP,scatter.randf()*TAU)
		var a=drift.x*scatter.randf_range(.024,.06)
		var b=drift.z*scatter.randf_range(.014,.034)
		var colour=ochre[scatter.randi_range(0,ochre.size()-1)]
		var start=count
		var n=(Vector3.UP+drift.z*.25).normalized()
		point(centre+a,n,colour)
		point(centre+b,n,colour.darkened(.24))
		point(centre-a,n,colour)
		point(centre-b+Vector3.UP*.012,n,colour.lightened(.126))
		tri(start,start+1,start+2)
		tri(start,start+2,start+3)

func straight(stage):
	await stage.split()
	flagstones()
	await stage.split()
	gutter()
	await stage.split()
	pole()
	await stage.split()
	tree()
	await stage.split()
	shop()
