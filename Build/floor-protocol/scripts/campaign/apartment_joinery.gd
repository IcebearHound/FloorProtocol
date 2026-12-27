extends "res://scripts/campaign/casting_surface.gd"
## A01 front doors. The pressed faces and the two halves of the lock are
## local to the original 1.48 x 2.52 leaf, even on a mid-swing restore.
const Locks=preload("res://scripts/campaign/foyer_leaf.gd")
const Indoor=preload("res://scripts/campaign/indoor_leaf.gd")
const Plan=preload("res://scripts/campaign/huaiyin_apartment.gd")
const TYPE=preload("res://assets/fonts/Oswald-Variable.ttf")
const SERIF=preload("res://assets/fonts/NotoSerifSC-Variable.ttf")
const BRUSH=preload("res://assets/fonts/horror_font.tres")
const SANS=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const PAPER=Color("f3e6c8")
const PETROL=Color("255654")
const SOOT=Color("303c3a")
const SILL=Color("898679")
const LACQUER=preload("res://assets/scullery/lacquer.png")
const SPINDLE=Vector3(1.34,1.033,0)
const FINISHES={
	101:[0,"794634","b28457"],102:[1,"48726b","535f57"],
	103:[2,"743932","98422c"],104:[2,"505b5b",""],
	201:[0,"654033","624635"],202:[1,"8f6746","52647a"],
	203:[2,"445656","9c7e55"],204:[2,"636452",""]
}
static var dies={}

static func instance(parent: Node3D,id: String,mesh: Mesh,reach:=18.) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=id; part.mesh=mesh; part.visibility_range_end=reach
	parent.add_child(part)
	return part

# Use the original number's Label3D so the local room identifier remains
# available to the story. Street pictograms don't belong on household enamel.
static func typeset(label: Label3D,font: Font,size: float,color: Color):
	label.set_meta("fitted_enamel",true)
	var icon=label.get_node_or_null("WayfindingIcon")
	if icon: icon.hide()
	label.font=font; label.font_size=96
	label.pixel_size=size/96.; label.offset=Vector2.ZERO
	label.modulate=color; label.outline_size=0
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.alpha_cut=Label3D.ALPHA_CUT_DISABLED
	label.double_sided=false; label.shaded=true
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func print_on(node: Node3D,ink: String,at: Vector3,size: float,color: Color,font: Font=SERIF,distance:=16.) -> Label3D:
	var label=Label3D.new()
	label.text=ink; label.position=at; label.visibility_range_end=distance
	typeset(label,font,size,color)
	node.add_child(label)
	return label

static func install(unit: Node3D):
	var frame=unit.get_node("DoorFrame")
	var door=frame.get_node("Door")
	var number=int(unit.get_meta("room_number"))
	var spec=FINISHES[number]
	var leaf=door.get_node("Leaf")
	for id in ["Handle","HandleInside"]: door.get_node(id).hide()
	if not dies.has("hardware"):
		dies.hardware=lockset()
		dies.lever=handle()
		var b=new()
		b.frame()
		dies.frame=b.bake()
	if not dies.has(spec[0]):
		var b=new()
		b.panels(spec[0])
		dies[spec[0]]=b.bake()
	# One enamel or varnish for the leaf and its relief, never the old
	# imported wood material shared with other buildings.
	var coat=new().surface(WOOD if spec[0]==0 else PAINT)
	coat.albedo_color*=Color(spec[1])
	if spec[0]==0: coat.uv1_scale=Vector3(.68,.51,.68)
	if spec[0]==2:
		coat.albedo_texture=Locks.OIL
		coat.albedo_color*=Color(1.92,1.78,1.58)
		coat.metallic=.23; coat.roughness=.46
	leaf.material_override=coat
	instance(door,"Panels",dies[spec[0]],26.).material_override=coat
	instance(door,"Fittings",dies.hardware)
	var lever=Indoor.ReturnSpring.new()
	lever.mesh=dies.lever; lever.position=SPINDLE
	lever.name="Spindle"; lever.visibility_range_end=16.
	door.add_child(lever)
	instance(frame,"ThresholdTrim",dies.frame,26.)
	if number%100==4:
		# The outer end of the lift pocket masks the x04 hinge. The
		# planted stop runs on its face instead of inside that wall.
		var stop=new()
		stop.box(Vector3(.172,1.284,.123),Vector3(.069,2.564,.046),SOOT,PAINT)
		stop.box(Vector3(.17,1.283,.148),Vector3(.039,2.563,.013),PETROL,PAINT)
		stop.casting(Vector3(.173,.13,.156),Vector3(.072,.259,.018),.008,IRON)
		stop.mount(frame,"PocketJamb",1,23.)
	var label=unit.get_node("EnamelSign/Lettering")
	typeset(label,TYPE,.213,PAPER)
	label.position.z=.049
	if unit.get_meta("occupied"):
		var landing=new()
		landing.mat(number,Color(spec[2]))
		landing.mount(frame,"Coir",1,14.)
	match number:
		102: window_pot(frame)
		103: red_paper(door)
		201: preload("res://scripts/campaign/swallow_landing.gd").upstairs(frame)
		202: cleaning_peg(frame)

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish==PAINT:
		m.uv1_triplanar=true; m.uv1_scale=Vector3(1.42,.84,1.42)
		m.albedo_texture=LACQUER
		m.albedo_color=Color(1.14,1.39,1.92)
		m.roughness=.53; m.metallic_specular=.31
		Surfaces.relief(m,Surfaces.OAK,.105)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# A slightly rubbed nose, a dark quirk and a broad, shallow bevel. The
# mitres meet without overlapping rails; all faces pick up the flashlight.
const ROUTER=[
	[0.,-.0006,.46],[.005,.005,.76],[.012,.018,1.08],[.021,.021,1.12],
	[.026,.014,.93],[.031,.012,.56],[.038,.018,1.06],[.047,.018,1.],
	[.063,.005,.68],[.069,.002,.47],[.078,.002,.67],[.094,.006,.96]
]
func field(x: float,y: float,w: float,h: float,scale:=1.):
	var at=Vector3(x,y,0)
	var corners=[Vector3(-1,-1,0),Vector3(-1,1,0),Vector3(1,1,0),Vector3(1,-1,0)]
	use(PAINT)
	for i in 4:
		var start=corners[i]; var end=corners[(i+1)%4]
		var outside=(start+end)*.5
		for j in range(1,ROUTER.size()):
			var a=ROUTER[j-1]; var b=ROUTER[j]
			var n=(outside*(b[1]-a[1])+Vector3.BACK*(b[0]-a[0])*scale).normalized()
			for edge in [a,b]:
				var size=Vector3(w*.5,h*.5,0)-Vector3.ONE*edge[0]*scale
				for corner in [start,end]:
					point(at+corner*size+Vector3.BACK*edge[1],n,Color(edge[2],edge[2],edge[2]))
			join(count-4,2,false)
	var inner=Vector3(w*.5,h*.5,0)-Vector3.ONE*ROUTER[-1][0]*scale
	for corner in corners: point(at+corner*inner+Vector3.BACK*.006,Vector3.BACK,Color("eeeae5"))
	tri(count-4,count-3,count-2); tri(count-4,count-2,count-1)

func panels(style: int):
	for side in [1,-1]:
		pose=Transform3D(Basis(Vector3.UP,0. if side>0 else PI),Vector3(.75,0,side*.045))
		match style:
			0:
				field(0.,1.746,1.136,1.254)
				field(0.,.541,1.136,.73)
			1:
				field(0.,2.168,1.124,.409,.74)
				field(0.,1.505,1.124,.743)
				for j in [-1,0,1]: field(.388*j,.543,.341,.709,.59)
			2:
				field(0.,1.736,.79,1.233,.78)
				for sign_x in [-1.,1.]:
					field(.505*sign_x,1.736,.156,1.233,.38)
				field(0.,.548,1.171,.709,.83)
				for i in 3:
					casting(Vector3(0,.409+.117*i,.009),Vector3(.727,.032,.012),.013,PAINT,Color("e9e3dc"))

static func lockset() -> ArrayMesh:
	var metal=Locks.new()
	for side in [1,-1]:
		metal.pose=Transform3D(Basis(Vector3.UP,0. if side>0 else PI),Vector3(.75,0,.045*side))
		metal.viewer(Vector3(0,1.59,.006),side<0)
		metal.lockset(Vector3((SPINDLE.x-.75)*side,SPINDLE.y,0),side)
	metal.pose=Transform3D.IDENTITY
	for y in [.287,1.242,2.243]:
		var pin=Vector3(.012,y,.053)
		for j in 3:
			metal.rod(pin+Vector3.UP*.041*j,pin+Vector3.UP*(.041*j+.039),.014,Locks.RIM,metal.METAL,12)
		metal.box(pin+Vector3(.026,.061,-.006),Vector3(.051,.116,.005),Locks.RIM,metal.METAL)
		for dy in [.023,.098]: metal.screw(pin+Vector3(.037,dy,-.0025),1.86*y)
	var edge=Basis(Vector3.UP,PI*.5)
	metal.pose=Transform3D(edge,Vector3(1.49,1.,0.))
	metal.soft(Vector3.ZERO,Vector3(.052,.005,.252),.007,Locks.RIM,metal.METAL,FACE)
	for y in [-.101,.101]: metal.screw(Vector3(0,y,.0025),y*8.)
	metal.box(Vector3(0,.033,.005),Vector3(.018,.028,.009),Locks.RIM,metal.METAL)
	return metal.bake()

static func handle() -> ArrayMesh:
	var grip=new()
	for s in [-1.,1.]:
		var at=Vector3(0,0,s*.108)
		grip.turn(at,[Vector2(.014,0),Vector2(.014,.026),Vector2(.019,.033),Vector2(.019,.043),
			Vector2(.012,.044),Vector2(.013,.168),Vector2(.018,.169),Vector2(.016,.178),Vector2(0,.184)],LIGHT,COPPER,20,Basis(Vector3.BACK,PI*.5))
		grip.rod(at-Vector3.RIGHT*.045,at-Vector3.RIGHT*.167,.0155,Color("744537"),PAINT,16)
	return grip.bake()

func frame():
	# A painted rebate and a shadow line on both sides of the original jamb.
	for side in [-1.,1.]:
		for x in [-.051,1.551]:
			box(Vector3(x,1.296,.105*side),Vector3(.108,2.592,.038),SOOT,PAINT)
			casting(Vector3(x,1.30,.127*side),Vector3(.089,2.596,.024),.008,PAINT,Color("44615b"))
			box(Vector3(x,1.30,.14*side),Vector3(.054,2.59,.009),PETROL,PAINT)
			casting(Vector3(x,.129,.143*side),Vector3(.106,.258,.018),.009,IRON)
		box(Vector3(.75,2.569,.115*side),Vector3(1.709,.093,.054),SOOT,PAINT)
		box(Vector3(.75,2.579,.144*side),Vector3(1.723,.065,.017),Color("506860"),PAINT)
		box(Vector3(.75,2.608,.153*side),Vector3(1.744,.018,.021),PETROL,PAINT)
	for x in [-.027,1.527]: box(Vector3(x,1.264,0),Vector3(.066,2.529,.212),SOOT,PAINT)
	box(Vector3(.75,2.548,0),Vector3(1.517,.06,.209),SOOT,PAINT)
	# Enamel rolls over the edge of the old sign. Two slotted, off-axis
	# screws and an ivory keyline, not a luminous floating door icon.
	var p=Vector3(.75,2.8,.147)
	casting(p,Vector3(.553,.302,.028),.028,IRON)
	casting(p+Vector3.BACK*.014,Vector3(.523,.272,.005),.024,GLAZE,PAPER)
	casting(p+Vector3.BACK*.017,Vector3(.507,.256,.005),.02,PAINT,PETROL)
	for x in [-.216,.216]: stud(p+Vector3(x,0,.02),.72)

func mat(number: int,dye: Color):
	var y=.022 if number<200 else .002
	var at=Vector3(.75,y+.005,.448)
	var width=1.08 if number==101 else .932+.062*(number%3)
	var half=width*.5
	soft(at,Vector3(width,.012,.585),.049,dye,CLOTH)
	if number==101: return # the red-bound insert is Zhang's own
	for side in [-1.,1.]:
		for i in 2:
			var tint=PAPER if i==1 else SOOT
			var w=.009 if i==1 else .019
			var gap=.036+i*.024
			box(at+Vector3((half-gap)*side,.0066,0),Vector3(w,.001,.585-gap*2),tint,CLOTH)
			box(at+Vector3(0,.0066,(.292-gap)*side),Vector3(width-2*gap+w,.001,w),tint,CLOTH)
		if number in [102,203]:
			for i in 29:
				box(at+Vector3(half*side,0,.018*(i-14)),Vector3(.043+.013*sin(i*2.),.005,.008),Color("bdab8d"),CLOTH)

static func red_paper(door: Node3D):
	# The paper is fixed to the upper field, clear of the viewer and latch.
	var paper=new()
	paper.pose=Transform3D(Basis(Vector3.BACK,PI*.25-.048),Vector3(.75,1.959,.053))
	paper.box(Vector3.ZERO,Vector3(.306,.306,.002),Color("bb3722"),CLOTH)
	for s in [-1.,1.]:
		paper.box(Vector3(.139*s,0,.0012),Vector3(.004,.278,.001),PAPER,CLOTH)
		paper.box(Vector3(0,.139*s,.0012),Vector3(.278,.004,.001),PAPER,CLOTH)
	var p=paper.mount(door,"SpringPaper",1,15.)
	var word=print_on(p,"福",Vector3(.75,1.959,.056),.222,Color("281c16"),BRUSH)
	word.rotation.z=-.048

static func window_pot(frame: Node3D):
	# A small wall-hung cutting on the plant-care neighbour's side; the
	# task plant is indoors. Nothing is placed on the walking surface.
	var b=new()
	var at=Vector3(-.552,1.199,.224)
	b.box(at,Vector3(.477,.026,.262),Color("956c46"),WOOD)
	for x in [-.175,.175]:
		b.rod(at+Vector3(x,-.21,-.136),at+Vector3(x,-.016,.075),.011,SHADE,IRON)
		b.box(at+Vector3(x,-.129,-.136),Vector3(.039,.214,.019),LIGHT,IRON)
		b.stud(at+Vector3(x,-.18,-.124),.6)
	b.mount(frame,"IronBrackets",1,14.)
	var plant=preload("res://scripts/campaign/ink_bay.gd").new()
	plant.vessel(true)
	plant.cascade()
	var pot=plant.mount(frame,"Pothos",1,14.)
	pot.transform=Transform3D(Basis(Vector3.UP,-.12).scaled(Vector3.ONE*.391),at+Vector3.UP*.013)

static func cleaning_peg(frame: Node3D):
	# The second-floor cleaning job is in 202. A broom hangs by its cord,
	# clear of the floor, existing job prop and door sweep.
	var b=new()
	var peg=Vector3(2.089,1.638,.184)
	b.casting(peg-Vector3.BACK*.086,Vector3(.389,.115,.036),.011,WOOD,Color("875437"))
	for x in [-.153,.153]: b.stud(peg+Vector3(x,0,-.067),.82)
	b.rod(peg-Vector3.BACK*.072,peg+Vector3.BACK*.018,.011,LIGHT,ZINC)
	b.rod(peg+Vector3.BACK*.009,peg+Vector3(0,.035,.015),.012,LIGHT,ZINC)
	b.pose=Transform3D(Basis(Vector3.BACK,-.055),peg)
	b.sweep(PackedVector3Array([Vector3(-.012,-.134,0),Vector3(-.03,-.035,0),
		Vector3(0,.017,0),Vector3(.03,-.035,0),Vector3(.012,-.134,0)]),.006,Color("7e4f33"),CLOTH)
	b.rod(Vector3(0,-1.202,0),Vector3(0,-.117,0),.019,Color("ca935c"),WOOD,12)
	for i in 6:
		b.rod(Vector3(0,-.17-i*.17,0),Vector3(0,-.156-i*.17,0),.021,Color("a4793b"),WOOD)
	for i in range(-11,12):
		var base=Vector3(i*.004,-1.083,0)
		var tip=Vector3(.017*i,-1.484+.017*sin(1.63*i)+.002*absf(i),.014*sin(i*18.))
		var reed=Color("9d713e").lerp(Color("dca855"),.5+.43*sin(2.24*i))
		b.rod(base,tip,.014,reed,CLOTH,6)
	for i in 3:
		b.soft(Vector3(0,-1.119-.079*i,0),Vector3(.143+i*.057,.027,.051),.019,Color("813328"),CLOTH)
	b.mount(frame,"BoundBroom",1,14.)
