extends "res://scripts/campaign/casting_surface.gd"
## The cups on the return shelf can be counted from the hatch. One chipped
## red cup belongs to the twelfth diner. When the list doubles that diner,
## repeat the *same* glaze, chip and hand-painted sprig, including on tape.
## Never spawn another serving, trigger or saved object.
const PRINT=preload("res://assets/night_round/one_each.png")
const NOTICE=Vector3(3.22,1.975,-7.881)
const COUNTER_NOTICE=Vector3(1.947,NOTICE.y,NOTICE.z)
const SPAN=Vector2(.92,1.38)
const WALL=Vector3(.105,1.339,-7.909)
const STEP=.159
const RIM=Color("225b63")
const AMBER=Color("9d5233")
const VERMILION=Color("ba3e21")
const CUP=Color("fff1d1")
const TWELFTH=11
static var shelves={}
static var twin: ArrayMesh
static var bulletin: ArrayMesh

static func seat(i: int) -> Vector3:
	return WALL+Vector3((i-6)*STEP,0.,.105-.008*cos(3.13*i))

# Rolled steel can lose enamel in layers, but a chip cannot stand proud of
# the lip. A few closely spaced sectors pick out one flaw on both red cups.
const LIP=[Vector2(.0468,.1),Vector2(.049,.101),Vector2(.050,.1045),Vector2(.048,.1075),
	Vector2(.045,.108),Vector2(.0436,.105),Vector2(.0442,.101)]
const WORN=Color("d39764")
const IRON_CORE=Color("533933")
const TEA=Color("884029")
const LEAF=Color("617854")
const DARK_LEAF=Color("425a40")
const FIRED=40
const SHADE_PASS=21
static var thirteenth: ArrayMesh

func surface(finish: int) -> StandardMaterial3D:
	if finish!=SHADE_PASS: return super.surface(finish)
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true; m.vertex_color_is_srgb=true
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func chipped_lip():
	# A sliver of cream ground and rust follows the split in the red glaze.
	var steps=[]
	for i in range(-FIRED/2,FIRED/2+1):
		steps.append(i*TAU/FIRED)
		if i in [-3,-2,-1]:
			for n in range(1,7): steps.append((i+n/7.)*TAU/FIRED)
	var profile=LIP.duplicate()
	profile.insert(2,Vector2(.04947,.10248))
	var k=count
	for a in steps:
		var radial=Vector3(sin(a),0.,cos(a))
		for j in profile.size():
			var p=profile[j]
			var rise=(profile[mini(j+1,profile.size()-1)]-profile[maxi(0,j-1)]).normalized()
			var norm=radial*rise.y-Vector3.UP*rise.x
			var size=Vector2((a+.221+.018*(j-3))/.157,(p.y-.1052)/.003).length()
			size+=.076*sin(41.*a+.6*j)+.092*cos(65.*a-2*j)
			if j>5: size+=1.4
			var tone=VERMILION
			if size<1.17: tone=Color("eac791")
			if size<.97: tone=WORN
			if size<.78: tone=IRON_CORE
			point(radial*p.x+Vector3.UP*p.y-norm*(.00063*(1.-smoothstep(.53,1.16,size))),norm,tone)
		if count>k+profile.size(): join(count-2*profile.size(),profile.size(),false)

# The flower and the lettering are thin printed strokes, not round wire.
# x, y, and half-width are in millimetres. On the cup, follow the same
# taper and normals as the wall, with only a transfer's worth of clearance.
func stroke(line: Array,tint: Color,depth: float=0.):
	use(GLAZE)
	var start=count
	for i in line.size():
		var p=line[i]
		var d=line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]
		var side=Vector2(-d.y,d.x).normalized()*p.z
		for edge in [1.,-1.]:
			var q=(Vector2(p.x,p.y)+side*edge)*.001
			if depth>.001:
				point(Vector3(q.x,q.y,depth),Vector3.BACK,tint)
			else:
				var r=.041+.065*(q.y-.004)+.00011+depth
				var z=sqrt(r*r-q.x*q.x)
				point(Vector3(q.x,q.y,z),Vector3(q.x,-.065*r,z).normalized(),tint)
		if i:
			var a=start+2*i-2
			tri(a,a+2,a+1); tri(a+2,a+3,a+1)

func sprig():
	# A red plum transfer: broken taper, separate sepals and a second
	# off-register pass of orange at the centre of the open blossoms.
	stroke([Vector3(-16,25,.33),Vector3(-12,33,.83),Vector3(-8,39,.66),Vector3(-5,45,.87),
		Vector3(-3,51,.46),Vector3(1,57,.68),Vector3(4,65,.48),Vector3(8,71,.22)],TEA)
	stroke([Vector3(-10,36,.47),Vector3(-14,42,.56),Vector3(-18,48,.31),Vector3(-20,55,.13)],TEA)
	stroke([Vector3(-5,45,.61),Vector3(1,46,.5),Vector3(6,49,.46),Vector3(12,52,.28),Vector3(17,57,.12)],TEA)
	stroke([Vector3(1,56,.55),Vector3(-3,61,.45),Vector3(-8,65,.34),Vector3(-11,71,.18)],TEA)
	for leaf in [[-17,47,-7,-2],[2,47,8,-5],[-2,51,-9,4],[4,64,9,2],[-8,64,2,8]]:
		var a=Vector3(leaf[0],leaf[1],.1)
		var end=a+Vector3(leaf[2],leaf[3],0)
		var arch=Vector3(0,1.3,1.57)
		stroke([a,a.lerp(end,.46)+arch,end],DARK_LEAF,.00004)
		stroke([a,a.lerp(end,.53)+arch*.72,end],LEAF,.00007)
	for bud in [Vector3(8,72,1),Vector3(-4,57,.87),Vector3(16,56,.72),Vector3(-19,54,.54),Vector3(-11,71,.43)]:
		var at=Vector3(bud.x,bud.y,.23)
		for j in 5:
			var a=j*TAU*.2+.19*bud.y
			var dir=Vector3(cos(a),sin(a),0)*bud.z
			stroke([at,at+dir*3.5+Vector3(0,0,1.49*bud.z),at+dir*5.2+Vector3(0,0,.74*bud.z),
				at+dir*5.5],VERMILION if j%3 else Color("d46134"),.0001)
		stroke([at-Vector3.RIGHT*1.3,at+Vector3.BACK,at+Vector3.RIGHT*1.2],Color("f3b645"),.00015)

func cup(personal: bool,style: int):
	var ink=VERMILION if personal else (RIM if style%3 else Color("2c4556"))
	var milk=CUP if personal else CUP.darkened((style%4)*.037)
	var sides=FIRED if personal else 20
	# The foot sits on the steel, not on the contact pass. Both thin
	# pinstripes share the wall's exact outer radius at each seam.
	turn(Vector3.ZERO,[Vector2(0,0),Vector2(.04,0),Vector2(.041,.004)],milk,GLAZE,sides)
	var from=Vector2(.041,.004)
	for y in [.014,.0175,.089,.091,.104]:
		var to=Vector2(.041+.065*(y-.004),y)
		turn(Vector3.ZERO,[from,to],ink if y in [.0175,.091] else milk,GLAZE,sides)
		from=to
	turn(Vector3.ZERO,[from,Vector2(.044,.104),Vector2(.039,.009),Vector2(0,.008)],milk,GLAZE,sides)
	if personal: chipped_lip()
	else: turn(Vector3.ZERO,LIP,ink,GLAZE,20)
	var curve=PackedVector3Array([Vector3(.042,.087,0),Vector3(.052,.087,0)])
	for i in 10:
		var a=PI*i/9.
		curve.append(Vector3(.056+.024*sin(a),.056+.031*cos(a),0))
	curve.append(Vector3(.04,.025,0))
	sweep(curve,.0067,ink if personal else milk,GLAZE,7)
	if personal: sprig()

func contact():
	# A very shallow annulus, lit by the steel underneath. Fade to exactly
	# zero by 59 mm. The extra cup owns its own print and its own occlusion.
	use(SHADE_PASS)
	var begin=count
	for ring in [Vector2(.059,0),Vector2(.051,.05),Vector2(.045,.19),Vector2(.04,.46),Vector2(.036,.57)]:
		var dye=Color("282318"); dye.a=ring.y
		for i in 16:
			var a=TAU*i/16.
			point(Vector3(cos(a)*ring.x,.00018,sin(a)*ring.x),Vector3.UP,dye)
		if count>begin+16: join(count-32,16)

# Scuffed stockroom stencils, shared by the slips in this single mesh.
# One centreline per digit in a 10 x 18 mm cell.
const GLYPHS=[
	[-5,0,-4,6,-2,9,2,9,4,6,5,0,4,-6,2,-9,-2,-9,-4,-6,-5,0],
	[-4,5,1,9,1,-9],
	[-5,5,-3,8,0,9,4,8,5,4,4,1,-5,-9,5,-9],
	[-5,7,-2,9,2,9,5,6,4,2,0,0,4,-1,5,-5,3,-8,0,-9,-4,-8,-5,-6],
	[3,-9,3,9,-5,-3,6,-3],
	[5,9,-4,9,-5,0,0,1,4,0,5,-5,3,-8,-1,-9,-5,-7],
	[4,8,1,9,-3,7,-5,1,-5,-5,-3,-8,1,-9,4,-7,5,-3,3,0,-1,1,-5,-1],
	[-5,9,5,9,-2,-9],
	[0,0,-4,2,-5,6,-2,9,2,9,5,6,4,2,0,0,-4,-2,-5,-6,-2,-9,2,-9,5,-6,4,-2,0,0],
	[-4,-8,-1,-9,3,-7,5,-1,5,5,3,8,-1,9,-4,7,-5,3,-3,0,1,-1,5,1]]
const PEN=Color("2c3b3b")
const PAPER=Color("eddcb7")

func number(i: int):
	var fresh=i>TWELFTH
	var aged=PAPER.darkened((i*7%5)*.027)
	var tint=Color("f5e3c0") if fresh else aged
	# The last slip is a later, slightly crooked insertion over a blank back.
	pose.basis=Basis(Vector3.BACK,-.052 if fresh else .016*sin(i*19.))
	box(Vector3.ZERO,Vector3(.088,.029,.0012),tint,GLAZE)
	stroke([Vector3(-31,-14,.54),Vector3(-31,14,.54)],AMBER,.00112)
	stroke([Vector3(-34,-14,.25),Vector3(-34,14,.25)],AMBER,.00112)
	for j in 3:
		var dash=Vector3(23+j*4,8-4*(i%4),.4)
		stroke([dash,dash+Vector3.RIGHT*2],aged.darkened(.21),.00112)
	var serial="%02d"%(i+1)
	for part in 2:
		var digit=GLYPHS[int(serial[part])]
		var line=[]
		for j in range(0,digit.size(),2):
			var y=digit[j+1]
			var x=digit[j]+(part-.5)*16+(.079*y if fresh else .012*y)
			line.append(Vector3(x,y,1.31+.11*sin(j*5+i)))
		stroke(line,PEN,.00112)

static func tag(i: int) -> Vector3:
	return WALL+Vector3((i-6)*STEP,.165,.0335)

func slot(i: int):
	pose=Transform3D(Basis.IDENTITY,tag(i))
	box(Vector3(0,0,-.005),Vector3(.102,.037,.01),Color("a0a896"),IRON)
	if i<=TWELFTH: number(i)
	else: box(Vector3.ZERO,Vector3(.088,.029,.0012),Color("baac89"),GLAZE)
	pose.basis=Basis.IDENTITY
	for side in [-1,1]:
		box(Vector3(side*.045,0,.0008),Vector3(.009,.034,.0032),LIGHT,ZINC)
		box(Vector3(side*.042,0,.0024),Vector3(.003,.034,.0012),LIGHT,ZINC)

func screw(at: Vector3):
	rod(at,at+Vector3.BACK*.009,.010,Color.WHITE,ZINC,12)
	box(at+Vector3.BACK*.009,Vector3(.012,.0019,.0013),Color("46413b"),IRON,Basis(Vector3.BACK,.58))

func cup_rail(notice: Vector3):
	pose=Transform3D(Basis.IDENTITY,WALL)
	casting(Vector3(0,.061,.0125),Vector3(2.124,.305,.023),.021,IRON,Color("718982"))
	soft(Vector3(0,-.012,.103),Vector3(2.124,.024,.204),.022,LIGHT,ZINC)
	rod(Vector3(-1.051,-.01,.204),Vector3(1.051,-.01,.204),.0075,IVORY,ZINC)
	for x in [-1.019,-.323,.323,1.019]:
		casting(Vector3(x,-.076,.021),Vector3(.037,.193,.026),.009,ZINC)
		rod(Vector3(x,-.126,.026),Vector3(x,-.02,.179),.009,SHADE,ZINC)
		for h in [.169,-.142]: screw(Vector3(x,h,.028 if h<0 else .02))
	for i in 13:
		slot(i)
		pose=Transform3D(Basis.IDENTITY,seat(i))
		if i<=TWELFTH: contact()
		if i<TWELFTH:
			pose.basis=Basis(Vector3.UP,.19*sin(i*3.6))
			cup(false,i)
	pose=Transform3D(Basis.IDENTITY,notice)
	casting(Vector3(0,0,-.014),Vector3(SPAN.x+.048,SPAN.y+.05,.027),.012,IRON,Color("213e3b"))
	for y in [-.68,.68]:
		casting(Vector3(0,y,.009),Vector3(.974,.03,.019),.006,ZINC,Color("927458"))
		for x in [-.446,.446]: screw(Vector3(x,y,.019))
	pose=Transform3D.IDENTITY

func print_mesh() -> ArrayMesh:
	# The two clamped edges stay flat. Paper bows between them, with the
	# shallow central fold matching the crease in the original ink.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N=22
	for j in N+1:
		for i in N+1:
			var uv=Vector2(i,j)/float(N)
			var x=uv.x-.5
			var y=.5-uv.y
			var slack=sin(PI*uv.y)
			var curl=.012*slack*(1.-.56*exp(-absf(x)*33.)+.17*sin(27.*x+5.*y))
			st.set_uv(uv)
			st.add_vertex(Vector3(x*SPAN.x,y*SPAN.y,.002+curl))
	for j in N:
		for i in N:
			var k=j*(N+1)+i
			for b in [k,k+1,k+N+1,k+1,k+N+2,k+N+1]: st.add_index(b)
	st.generate_normals()
	var paper=StandardMaterial3D.new()
	paper.albedo_texture=PRINT; paper.roughness=.83
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paper.emission_enabled=true; paper.emission_texture=PRINT
	paper.emission=Color.WHITE; paper.emission_energy_multiplier=.075
	st.set_material(paper)
	return st.commit()

static func piece(parent: Node3D,key: String,form: Mesh,at: Vector3) -> MeshInstance3D:
	var item=MeshInstance3D.new()
	item.name=key; item.mesh=form; item.position=at
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visibility_range_end=16.
	parent.add_child(item)
	return item

static func install_counter(parent: Node3D) -> MeshInstance3D:
	return install(parent,false,COUNTER_NOTICE)

static func install(parent: Node3D,two: bool,at: Vector3=NOTICE) -> MeshInstance3D:
	# Both takes use the wall beyond the pressure reducers. Only the live
	# kitchen is narrower. The extra diner changes a cup, not the room.
	var kit=new()
	if not shelves.has(at):
		kit.cup_rail(at)
		shelves[at]=kit.bake()
	if not bulletin:
		bulletin=kit.print_mesh()
		var last=new(); last.cup(true,TWELFTH); twin=last.bake()
		var extra=new(); extra.contact()
		extra.pose.origin=tag(TWELFTH+1)-seat(TWELFTH+1)+Vector3.BACK*.0013
		extra.number(TWELFTH+1)
		thirteenth=extra.bake()
	piece(parent,"ReturnShelf",shelves[at],Vector3.ZERO)
	piece(parent,"OneEach",bulletin,at)
	piece(parent,"TeaTwelve",twin,seat(TWELFTH))
	var copy=piece(parent,"SpareCup",twin,seat(TWELFTH+1))
	piece(copy,"LooseSlip",thirteenth,Vector3.ZERO)
	copy.visible=two
	return copy
