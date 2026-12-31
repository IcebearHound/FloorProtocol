extends "res://scripts/campaign/casting_surface.gd"
## The bathroom has a square throat, then opens directly into the brick
## gallery. In this frame -Z is the rung wall, +Z the walk out to the gates.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Finish=preload("res://scripts/campaign/lost_architecture.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const FRAME=Basis(Vector3.UP,PI*.5)
const FIRST=-.16
const PITCH=Path.RUNG
const RAIL=.348
const BAR=-.368
const KNOT=FIRST-13.*PITCH
const PULL=Vector3(.349,.068,-.253)
const RUST=Color("a16a4c")
const DARK=Color("575363")
const CORD=Color("ef3523")
const CEMENT=11
const DIFFUSER=12
const TAG=13
const RUNG_COUNT=33

var originals={}
var root: Node3D
var leaf: MeshInstance3D
var front_strap: MeshInstance3D
var extra=[]

func surface(finish: int) -> StandardMaterial3D:
	if finish==TAG:
		return Finish.enamel_print(preload("res://assets/fieldwork/half_landing/depth_07.png"),.23)
	if finish==CEMENT:
		var stone=super.surface(PAINT)
		stone.albedo_texture=Finish.CONCRETE
		stone.roughness_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Roughness.jpg")
		stone.roughness=.74
		stone.uv1_triplanar=true
		stone.uv1_scale=Vector3.ONE*.68
		Surfaces.relief(stone,Surfaces.PLASTER,.65)
		return stone
	if finish==DIFFUSER:
		var bulb=super.surface(GLAZE)
		bulb.emission_enabled=true
		bulb.emission=Color("ffd29a")
		bulb.emission_energy_multiplier=1.44
		return bulb
	return super.surface(finish)

# Stain the concrete itself, strongest at the seams and under the mounts.
# These faces stop at the original lining; no rear wall across the gallery.
func lining(low: float,high: float):
	const COLS=32
	var rows=ceili((high-low)/.17)
	use(CEMENT)
	for wall in 4:
		var side=Basis(Vector3.UP,wall*PI*.5)
		for j in rows+1:
			var y=lerpf(low,high,float(j)/rows)
			for i in COLS+1:
				var x=1.096*(float(i)/COLS-.5)
				var stream=sin(81.*x+wall*6.+.76*sin(y*3.5))
				var stain=smoothstep(.61,1.,stream)*(.38+.21*sin(2.*y+wall))
				var shade=.56+.44*smoothstep(.0,.17,.55-absf(x))
				var tint=Color("c2bdba").lerp(Color("574537"),stain)
				if wall==0: tint=tint.lerp(RUST,.36*(1.-smoothstep(.0,.067,absf(absf(x)-RAIL))))
				var k=count
				point(side*Vector3(x,y,-.547),side.z,Color(tint.r*shade,tint.g*shade,tint.b*shade))
				if j>0 and i>0:
					tri(k-COLS-2,k-1,k); tri(k-COLS-2,k,k-COLS-1)

func hoop(y: float):
	for wall in 4:
		pose=Transform3D(Basis(Vector3.UP,wall*PI*.5),Vector3(0,y,0))
		box(Vector3(0,0,-.538),Vector3(1.072,.05,.015),DARK,IRON)
		for side in [-1,1]:
			stud(Vector3(side*.45,0,-.53),.88)
	pose=Transform3D.IDENTITY

func anchor(y: float,side: int):
	var x=side*RAIL
	casting(Vector3(x,y,-.532),Vector3(.104,.154,.026),.014,IRON)
	for k in [-1,1]: stud(Vector3(x,y+.052*k,-.518),1.03)
	rod(Vector3(x,y,-.52),Vector3(x,y,BAR),.018,SHADE,ZINC,12)
	rod(Vector3(x,y-.035,BAR),Vector3(x,y+.035,BAR),.04,RUST,IRON,16)
	stud(Vector3(x,y,BAR+.037))

func runs(low: float,high: float):
	for side in [-1,1]:
		var at=Vector3(side*RAIL,0,BAR)
		rod(at+Vector3.UP*low,at+Vector3.UP*high,.027,Color.WHITE,ZINC,18)
	# The ochre return and a smaller cable meet the side of each guard.
	for i in 2:
		var at=Vector3(-.491,0,-.247+.088*i)
		rod(at+Vector3.UP*low,at+Vector3.UP*high,.027 if i==0 else .011,Color.WHITE,COPPER if i==0 else RUBBER,14)

func rung(y: float,knot: bool):
	var bar=Vector3(0,y,BAR)
	rod(bar-Vector3.RIGHT*RAIL,bar+Vector3.RIGHT*RAIL,.019,IVORY,ZINC,16)
	for side in [-1,1]:
		var end=bar+Vector3.RIGHT*side*RAIL
		var toward=Vector3.LEFT*side
		rod(end+toward*.014,end+toward*.044,.026,RUST,IRON,12)
		rod(end+toward*.044,end+toward*.052,.022,SHADE,ZINC,12)
		# Two flattened grip lands with a milled edge, not floating stripes.
		var grip=bar+Vector3.RIGHT*.192*side
		rod(grip-Vector3.RIGHT*.064,grip+Vector3.RIGHT*.064,.0204,SHADE,ZINC,16)
		for k in [-1,1]:
			var seam=grip+Vector3.RIGHT*.061*k
			rod(seam-Vector3.RIGHT*.002,seam+Vector3.RIGHT*.002,.021,RUST,IRON,12)
	if not knot: return
	# A single strand wound around the shoulder, with two frayed ends.
	var winding=PackedVector3Array()
	for j in 61:
		var t=j*TAU/12.
		winding.append(bar+Vector3(-.296+j*.00064,.023*cos(t),.023*sin(t)))
	sweep(winding,.0047,CORD,CLOTH)
	for s in [-1.,1.]:
		var tail=PackedVector3Array()
		for j in 15:
			var t=j/14.
			tail.append(bar+Vector3(-.276+s*(.008+.034*t)+.023*sin(t*6.),.019-t*(.17+s*.059),.012+.032*sin(t*2.5)))
		sweep(tail,.0055,CORD,CLOTH)

func lamp(y: float):
	var hub=Vector3(-.458,y,-.159)
	var up=Vector3.UP
	for s in [-1,1]:
		var end=hub+up*.132*s
		rod(end+Vector3.LEFT*.086,end,.016,RUST,IRON)
		rod(end-up*.018,end+up*.018,.056,Color.WHITE,IRON,16)
		rod(end+up*.018*s,end+up*.026*s,.042,Color.WHITE,COPPER,16)
		var pin=Vector3(-.491,y+s*.209,-.247)
		rod(pin+up*.018,pin-up*.018,.034,Color.WHITE,ZINC,14)
		box(pin+Vector3.LEFT*.032,Vector3(.054,.029,.041),SHADE,IRON)
	rod(hub-up*.123,hub+up*.123,.034,IVORY,DIFFUSER,18)
	for i in 8:
		var line=hub+Vector3.RIGHT.rotated(up,i*PI*.25)*.048
		rod(line-up*.12,line+up*.12,.0035,Color.WHITE,IRON,6)
	for s in [-1,1]:
		rod(hub+up*.052*s,hub+up*.061*s,.051,SHADE,IRON,16)

func sole(y: float,shoulder: float):
	for side in [-1,1]:
		var base=Vector3(RAIL*side,y,BAR)
		soft(base+Vector3.UP*.012,Vector3(.163,.024,.276),.026,RUST,IRON)
		rod(base,base+Vector3.UP*.093,.042,Color.WHITE,ZINC,16)
		for s in [-1,1]: stud(base+Vector3(0,.024,.093*s),1.38,Basis.IDENTITY)
		# The ladder is freestanding inside the brick vault. Brace it at
		# the actual cut through the crown, not in midair under the arch.
		var neck=Vector3(base.x,shoulder-.53,BAR)
		rod(neck,Vector3(base.x,shoulder+.19,-.52),.022,SHADE,ZINC,12)
		rod(neck-Vector3.UP*.032,neck+Vector3.UP*.032,.038,RUST,IRON,16)
	for i in 2:
		var pipe=Vector3(-.491,y,-.247+.088*i)
		rod(pipe,pipe+Vector3.UP*.072,.043 if i==0 else .022,SHADE,IRON,14)

# Leaf coordinates are measured from the centre of the *closed* plank.
# Both hinge knuckles and the brass lift bail ride its original animation.
func strap(x: float):
	soft(Vector3(x,-.064,0),Vector3(.072,.021,1.043),.019,SHADE,IRON)
	for z in [-.465,-.18,.17,.435]:
		stud(Vector3(x,-.075,z),.91,Basis(Vector3.RIGHT,PI))
	soft(Vector3(x,.005,.466),Vector3(.068,.012,.145),.017,SHADE,ZINC)
	for z in [.417,.484]: stud(Vector3(x,.011,z),.81,Basis.IDENTITY)
	var pin=Vector3(x,.012,.546)
	rod(pin-Vector3.RIGHT*.078,pin+Vector3.RIGHT*.078,.011,SHADE,ZINC,14)
	for i in [-1,0,1]:
		var joint=pin+Vector3.RIGHT*.049*i
		rod(joint-Vector3.RIGHT*.023,joint+Vector3.RIGHT*.023,.019,Color.WHITE,COPPER,16)

func fittings():
	strap(.447)
	for s in [-1,1]:
		var seat=PULL+Vector3.RIGHT*.081*s
		soft(seat-Vector3.UP*.061,Vector3(.047,.013,.087),.014,Color.WHITE,IRON)
		for k in [-1,1]: stud(seat+Vector3(0,-.054,.028*k),.62,Basis.IDENTITY)
		rod(seat-Vector3.UP*.06,seat-Vector3.UP*.032,.016,Color.WHITE,COPPER,14)
	var path=PackedVector3Array()
	for s in [-1,1]:
		for j in 7:
			var t=(j if s<0 else 6-j)*PI/12.
			path.append(PULL+Vector3(s*(.056+.025*cos(t)),-.026+.026*sin(t),0))
	sweep(path,.0115,Color.WHITE,COPPER,12)
	rod(PULL-Vector3.RIGHT*.054,PULL+Vector3.RIGHT*.054,.013,IVORY,ZINC,16)

func fit(map: Node3D,entry: Node3D,cover: Node3D):
	var shaft=cover.get_parent()
	var wall=shaft.get_node_or_null("ShaftLining_0") as MeshInstance3D
	if not wall: return # The compact preview has its own, mirrored shaft.
	root=Node3D.new()
	root.name="DrainIronwork"
	shaft.add_child(root)
	root.global_transform=map.global_transform*Transform3D(FRAME,entry.get_meta("shaft_center"))
	var floor_y=root.to_local(map.to_global(entry.get_meta("climb_bottom"))).y-.08
	# The graded map shortens the lining. Read the installed jamb so the
	# detailed inner faces and the original collision always end together.
	var shell=(root.global_transform.affine_inverse()*wall.global_transform)*wall.get_aabb()
	var shoulder=shell.position.y
	lining(shoulder,shell.end.y)
	runs(floor_y,-.085)
	sole(floor_y,shoulder)
	for y in [-.112,shoulder*.52,shoulder+.035]: hoop(y)
	for side in [-1,1]:
		for y in [-.32,-1.92,-3.52,-5.12]:
			if y>shoulder+.67: anchor(y,side)
		anchor(shoulder+.19,side)
		var cap=Vector3(side*RAIL,-.087,BAR)
		rod(cap,cap+Vector3.DOWN*.041,.03,Color.WHITE,COPPER,18)
	for i in RUNG_COUNT: rung(FIRST-i*PITCH,i in [6,13])
	for y in [-1.48,shoulder+.63]:
		lamp(y)
		var glow=OmniLight3D.new()
		root.add_child(glow)
		glow.position=Vector3(-.366,y,-.159)
		glow.light_color=Color("ffcf92")
		glow.light_energy=.53
		glow.omni_range=1.86
		glow.light_specular=.48
		glow.distance_fade_enabled=true
		glow.distance_fade_begin=12.
		glow.distance_fade_length=5.
	var ladder=attach(root,"RivetedLadder")
	ladder.visibility_range_end=180.
	sections.clear(); offsets.clear(); tool=null
	for node in [shaft.get_node_or_null("AlignedLadder"),shaft.get_node_or_null("LadderAnchors")]:
		if node:
			originals[node]=node.visible
			node.hide()
	var trim=get_script().new()
	trim.fittings()
	leaf=trim.attach(cover,"LiftBailAndStraps")
	leaf.visibility_range_end=42.
	leaf.transform=Transform3D(FRAME,Vector3(-.55,0,0))
	# The other strap belongs entirely to the boards that buckle at night.
	var lip=get_script().new()
	lip.strap(-.447)
	front_strap=lip.attach(cover,"FrontHingeStrap")
	front_strap.visibility_range_end=42.
	front_strap.transform=leaf.transform
	for side in [-1,1]:
		var palm=Hand.new()
		root.add_child(palm)
		palm.scale=Vector3(side,1,1)*1.06
		palm.rotation.z=PI
		palm.flesh.set_shader_parameter("stain",Color("e8c7a9"))
		palm.hide()
		extra.append(palm)

func answer(amount: float,clock: float):
	for i in extra.size():
		var hand=extra[i]
		if not is_instance_valid(hand): continue
		var grip=smoothstep(0.,.78,amount-.17*i)
		hand.visible=grip>0.
		if hand.visible:
			hand.position=Vector3((2*i-1)*.165,KNOT+.073+.085*(1.-grip),lerpf(-.626,BAR+.039,grip))
			hand.reach(clock,grip*.94,.32)

func restore():
	for node in originals:
		if is_instance_valid(node): node.visible=originals[node]
	originals.clear()
	for node in [root,leaf,front_strap]:
		if is_instance_valid(node): node.hide(); node.queue_free()
	root=null; leaf=null; front_strap=null
	extra.clear()

# Only the false return repeats. Its construction, grip diameter, vertical
# pitch, conduit and knot are the same ones the player just passed.
func repeat_bay():
	var end=Path.SHAFT-.16
	lining(-.16,end)
	runs(-.16,end)
	hoop(.8)
	for side in [-1,1]:
		for y in [.48,1.76]: anchor(y,side)
	for i in 7: rung(i*PITCH,i==0)
	lamp(1.12)
	var plate=Vector3(0,.16,-.524)
	casting(plate,Vector3(.302,.15,.025),.023,IRON)
	use(TAG)
	var first=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE]:
		tool.set_uv(uv)
		point(plate+Vector3((uv.x-.5)*.296,(.5-uv.y)*.148,.013),Vector3.BACK,Color.WHITE)
	tri(first,first+1,first+2); tri(first,first+2,first+3)
