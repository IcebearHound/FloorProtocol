extends "res://scripts/campaign/residential_mesh.gd"
## The first door is checked from both sides. All measurements are in the
## moving hinge's frame, not world space: a save can start with the door open.
const OIL=preload("res://assets/fieldwork/foyer_oil.png")
const PATINA=preload("res://assets/fieldwork/old_brass.png")
const Receivers=preload("res://scripts/campaign/home_patio_receivers.gd")
const FACE=Basis(Vector3.RIGHT,PI/2.)
const RIM=Color("fff4df")
const DARK=Color("715447")

# Mechanical response follows the replicated leaf itself. Nobody takes a
# second input lock; a blocked door stays blocked. The cord trails the grip,
# then settles under gravity. No per-tick work once the door is still.
class Latch extends Node3D:
	var grip=Node3D.new()
	var cord: MeshInstance3D
	var last_angle=0.
	var last_speed=0.
	var age=1.
	var swing=0.
	var rate=0.
	var short_press=false

	# Give a blocked local attempt some travel, with a hard stop. Never
	# rotate the actual leaf or write a door flag on the client.
	func test_bolt() -> bool:
		if age<.38: return false
		short_press=true
		age=0.
		rate=1.28
		set_process(true)
		return true

	func _ready():
		last_angle=get_parent().rotation.y
		set_notify_transform(true)
		set_process(false)

	func _notification(what: int):
		if what==NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
			set_process(true)

	func _process(delta: float):
		var angle=get_parent().rotation.y
		var change=angle-last_angle
		var speed=clampf(change/maxf(delta,.001),-2.5,2.5)
		# Ignore initial placement and a save/authority snap.
		if absf(change)>.55:
			speed=0.; last_speed=0.; age=1.; swing=0.; rate=0.
		elif absf(last_angle)<.024 and absf(angle)>=.024:
			short_press=false; age=0.
		rate+=(speed-last_speed)*1.8
		last_angle=angle; last_speed=speed
		age+=delta
		var press=smoothstep(0.,.08,age)*(1.-smoothstep(.1,.38,age))
		if short_press:
			press=smoothstep(0.,.052,age)*(1.-smoothstep(.07,.18,age))
			press+=.48*smoothstep(.12,.19,age)*(1.-smoothstep(.2,.29,age))
		grip.rotation.z=(-.162 if short_press else -.39)*press
		var remaining=minf(delta,.2)
		while remaining>0.:
			var dt=minf(remaining,1./120.)
			rate-=(swing*82.+rate*5.8)*dt
			swing+=rate*dt
			# The inner face stops the tassel before it passes through.
			if swing<-.21: swing=-.21; rate=absf(rate)*.32
			remaining-=dt
		if age>=.38 and is_zero_approx(speed) and absf(swing)+absf(rate)<.012:
			swing=0.; rate=0.; set_process(false)
		cord.basis=Basis(Vector3.BACK,-grip.rotation.z)*Basis(Vector3.RIGHT,swing)

static func install(pivot: Node3D,layer: int):
	var leaf=pivot.get_node("Door") as MeshInstance3D
	var bounds=leaf.transform*leaf.get_aabb()
	var enamel=StandardMaterial3D.new()
	enamel.albedo_texture=OIL; enamel.roughness=.57
	enamel.uv1_scale=Vector3(1.,bounds.size.y/bounds.size.x,1.)
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	leaf.set_surface_override_material(0,enamel)
	# Preserve the original mesh's bounds for lens placement, its hit body,
	# and the target/hinge relationship used by co-op and the visitor AI.
	Receivers.split(leaf,pivot,layer,Vector3.BACK)
	leaf.set_meta("home_receiver_mesh",leaf.mesh)
	for side in [-1,1]:
		var b=new()
		b.pose=Transform3D(Basis(Vector3.UP,PI if side<0 else 0.),Vector3(bounds.get_center().x,0.,bounds.size.z*.5*side))
		b.face(side)
		var exterior=side>0
		var trim=b.mount(pivot,"PorchBrass" if exterior else "HallBrass",1 if exterior else layer,20.)
		trim.set_meta("home_portal_side","outside" if exterior else "inside")
		if exterior: trim.set_meta("home_exterior",true)
	fit_latch(pivot,bounds,layer)

static func fit_latch(pivot: Node3D,bounds: AABB,layer: int):
	var latch=Latch.new(); latch.name="Latch"
	latch.position=Vector3(bounds.get_center().x-.354,1.024,0.)
	latch.add_child(latch.grip); latch.grip.name="Spindle"
	var offset=bounds.size.z*.5
	for side in [-1,1]:
		var b=new()
		b.pose.origin=Vector3(0.,0.,offset*side)
		b.soft(Vector3(.067,0,.064*side),Vector3(.142,.023,.024),.011,RIM,METAL,FACE,.006)
		b.soft(Vector3(.082,0,.064*side),Vector3(.104,.024,.025),.01,Color("483328"),GLAZE,FACE,.006)
		var arm=b.mount(latch.grip,"Outside" if side>0 else "Inside",1 if side>0 else layer,20.)
		if side>0: arm.set_meta("home_exterior",true)
	var tassel=new(); tassel.knot(Vector3.ZERO)
	latch.cord=tassel.mount(latch.grip,"LuckyCord",layer,16.)
	latch.cord.position=Vector3(.032,0,-offset-.064)
	pivot.add_child(latch)

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish==PAINT or finish==METAL:
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*(1.125 if finish==PAINT else 5.)
		m.albedo_texture=OIL if finish==PAINT else PATINA
		m.roughness=.57 if finish==PAINT else .38
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if finish==METAL:
			m.metallic=.4
			m.albedo_color=Color(1.28,1.62,2.18)
	return m

func face(side: int):
	for x in [-.166,.166]:
		for span in [Vector2(.14,.897),Vector2(1.72,2.476)]:
			moulding(Vector3(x,(span.x+span.y)*.5,0),Vector3(.279,span.y-span.x,0))
	moulding(Vector3(0,1.318,0),Vector3(.61,.288,0))
	# The real peephole anchor is 1.582 m above this sill. Leave clearance
	# in front of the lens (camera sits 25 mm past the outer surface).
	viewer(Vector3(-.0062*side,1.582,0),side<0)
	lockset(Vector3(-.354*side,1.024,0),side)
	letter_slot(Vector3(0,1.024,0))

func moulding(center: Vector3,size: Vector3):
	# Continuous mitred profile. The dark rebates read even under indirect
	# light, while the bevels pick up the torch as it moves across the door.
	var corners=[Vector3(-1,-1,0),Vector3(-1,1,0),Vector3(1,1,0),Vector3(1,-1,0)]
	var profile=[[0.,-.0004,.44],[.005,.003,.74],[.007,.012,1.08],[.011,.014,1.12],[.016,.013,1.],
		[.021,.006,.69],[.026,.005,.42],[.031,.009,.76],[.036,.009,.91],[.041,-.0004,.65]]
	use(PAINT)
	for j in 4:
		var a=corners[j]; var b=corners[(j+1)%4]
		var out=Vector3.BACK.cross(b-a).normalized()
		for i in range(1,profile.size()):
			var p=profile[i-1]; var q=profile[i]
			var normal=(out*(q[1]-p[1])+Vector3.BACK*(q[0]-p[0])).normalized()
			for row in [p,q]:
				for corner in [a,b]:
					point(center+corner*(size*.5-Vector3.ONE*row[0])+Vector3.BACK*row[1],normal,Color(row[2],row[2],row[2]))
			tri(count-4,count-3,count-1); tri(count-4,count-1,count-2)

func viewer(at: Vector3,inside: bool):
	turn(at,[Vector2(.031,-.0008),Vector2(.031,.002),Vector2(.028,.004),Vector2(.015,.004),Vector2(.012,.003)],RIM,METAL,36,FACE)
	turn(at,[Vector2(.022,.003),Vector2(.021,.009),Vector2(.018,.011),Vector2(.011,.011),Vector2(.010,.006)],Color("dcd8cc"),METAL,32,FACE)
	turn(at,[Vector2(.011,.006),Vector2(.008,.008),Vector2(0,.009)],Color("112333"),GLAZE,24,FACE)
	rod(at+Vector3(-.004,.004,.008),at+Vector3(-.004,.004,.0094),.0018,Color("a7dcdb"),GLAZE)
	if inside:
		# Swing-away dust cover, parked open beside the lens.
		var lid=at+Vector3(.054,.002,.008)
		rod(lid,lid+Vector3.BACK*.003,.024,RIM,METAL,28)
		rod(lid+Vector3.BACK*.003,lid+Vector3.BACK*.004,.019,DARK,METAL,28)
		soft(at+Vector3(.03,.014,.009),Vector3(.03,.003,.012),.005,RIM,METAL,FACE)
		screw(at+Vector3(.024,.014,.011),.7)
	else:
		for x in [-.025,.025]: screw(at+Vector3(x,0,.004),x*21.)

func screw(at: Vector3,slant: float):
	rod(at-Vector3.BACK*.001,at+Vector3.BACK*.001,.0038,RIM,METAL,12)
	box(at+Vector3.BACK*.0011,Vector3(.006,.0012,.0004),INK,GLAZE,Basis(Vector3.BACK,slant))

func lockset(at: Vector3,side: int):
	soft(at,Vector3(.077,.007,.285),.016,DARK,METAL,FACE)
	soft(at+Vector3.BACK*.005,Vector3(.068,.008,.276),.013,RIM,METAL,FACE)
	for i in [-1,1]: screw(at+Vector3(0,.124*i,.009),i*1.2)
	var key=at+Vector3(0,-.074,.008)
	turn(key,[Vector2(.024,0),Vector2(.021,.008),Vector2(.017,.01),Vector2(0,.01)],Color("c1b8ae"),METAL,28,FACE)
	if side<0:
		soft(key+Vector3.BACK*.018,Vector3(.038,.023,.012),.005,RIM,METAL,FACE)
	else:
		box(key+Vector3.BACK*.01,Vector3(.004,.019,.001),INK,GLAZE)
	turn(at,[Vector2(.031,.008),Vector2(.029,.014),Vector2(.022,.018),Vector2(.017,.021),
		Vector2(.013,.029),Vector2(.013,.051),Vector2(.016,.058),Vector2(.014,.072),Vector2(0,.075)],RIM,METAL,28,FACE)

func knot(at: Vector3):
	# A short lucky cord makes this particular handle easy to recognise.
	var red=Color("ae3520")
	tube([at+Vector3(0,-.085,-.006),at+Vector3(-.005,.012,-.015),at+Vector3(-.005,.014,.012),
		at+Vector3(.004,-.017,.016),at+Vector3(0,-.085,-.006)],.0022,red,GLAZE)
	var bead=at+Vector3(0,-.098,-.006)
	turn(bead,[Vector2(.003,-.014),Vector2(.011,-.008),Vector2(.012,.003),Vector2(.008,.011),Vector2(.002,.013)],red,GLAZE,16)
	rod(bead+Vector3.DOWN*.017,bead+Vector3.DOWN*.01,.007,RIM,METAL)
	for i in 8:
		var d=Vector3(cos(i*2.4),0,sin(i*2.4))
		rod(bead+Vector3.DOWN*.015+d*.003,bead+Vector3.DOWN*(.073+.004*sin(i))+d*.007,.003,red,GLAZE,6)

func letter_slot(at: Vector3):
	soft(at,Vector3(.292,.008,.074),.01,DARK,METAL,FACE)
	soft(at+Vector3.BACK*.005,Vector3(.286,.007,.067),.009,RIM,METAL,FACE)
	box(at+Vector3.BACK*.009,Vector3(.239,.039,.003),INK,GLAZE)
	soft(at+Vector3(0,.003,.012),Vector3(.234,.005,.034),.002,Color("d4c6b0"),METAL,FACE)
	for x in [-.13,.13]: screw(at+Vector3(x,0,.009),x*8.)

# The same A02 identifier appears much later on the service plan.
static func letter_box(home: Node3D):
	var b=new()
	var base=Vector3(-2.593,1.9,5.291)
	b.pose.origin=base
	var paint=Color("e0efe5")
	b.soft(Vector3(0,0,-.072),Vector3(.493,.133,.39),.014,paint,PAINT,FACE)
	b.soft(Vector3(0,.206,-.064),Vector3(.534,.057,.19),.011,paint,PAINT,Basis(Vector3.RIGHT,.145))
	b.soft(Vector3(0,.177,.025),Vector3(.531,.012,.029),.004,paint,PAINT,FACE)
	b.soft(Vector3(0,.003,-.005),Vector3(.456,.004,.345),.013,INK,GLAZE,FACE)
	b.soft(Vector3(0,.003,0),Vector3(.449,.009,.338),.011,Color.WHITE,PAINT,FACE)
	b.soft(Vector3(0,.101,.005),Vector3(.364,.009,.054),.018,Color("181819"),GLAZE,FACE)
	b.soft(Vector3(0,.119,.022),Vector3(.379,.016,.041),.006,paint,PAINT,Basis(Vector3.RIGHT,.35))
	b.rod(Vector3(-.192,.138,.014),Vector3(.192,.138,.014),.006,RIM,METAL)
	for x in [-.231,.231]:
		for y in [-.098,.114]: b.rod(Vector3(x,y-.033,-.004),Vector3(x,y+.033,-.004),.009,RIM,METAL)
	for j in 8:
		b.soft(Vector3(-.139+j*.04,-.135,.005),Vector3(.022,.004,.009),.004,INK,GLAZE,FACE,.001)
	var lock=Vector3(.17,-.026,.005)
	b.rod(lock,lock+Vector3.BACK*.012,.024,RIM,METAL,24)
	b.box(lock+Vector3.BACK*.012,Vector3(.004,.022,.002),INK,GLAZE)
	var plate=Vector3(-.029,-.026,.012)
	b.soft(plate-Vector3.BACK*.004,Vector3(.268,.007,.136),.004,Color("332d2a"),GLAZE,FACE)
	for x in [-.128,.128]: b.screw(plate+Vector3(x,0,.001),x*9.)
	var frame=b.mount(home,"PostBox",1,31)
	var tag=MeshInstance3D.new(); tag.name="Address"
	var quad=QuadMesh.new(); quad.size=Vector2(.262,.131)
	var ink=StandardMaterial3D.new()
	ink.albedo_texture=preload("res://assets/fieldwork/porch_number.png")
	ink.roughness=.48; ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	quad.material=ink; tag.mesh=quad; tag.position=base+plate
	tag.visibility_range_end=31; tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(tag)
