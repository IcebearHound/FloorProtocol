extends "res://scripts/campaign/casting_surface.gd"
## Original service walker, fitted in metres to the existing nineteen bone
## inspection rig. One opaque mesh shared by deployed and folded instances;
## bolts, pistons and treads follow rigid weights rather than blending rubber
## into the motor. The scan and network origin are still on the live body.
const HIPS=[3,7,11,15]
static var hull: ArrayMesh
# All unlit lenses use the same immutable glass. Keep it with the
# shared hull when a carried copy becomes a world pickup or vice versa.
static var unlit: StandardMaterial3D
var scale_to_metres=1.
var bone_ids=PackedInt32Array([0,0,0,0])
var weight=PackedFloat32Array([1.,0.,0.,0.])

func bind_to(bone: int):
	bone_ids[0]=bone

func use(finish: int):
	super.use(finish)
	tool.set_bones(bone_ids)
	tool.set_weights(weight)

const NOSE=Basis(Vector3.RIGHT,-PI*.5)
const CREAM=Color("f1e3c4")
const OCHRE=Color("f6a842")
const WINDOW=11
const GLOW=12
const TAIL=13

func surface(finish: int) -> StandardMaterial3D:
	if finish not in [WINDOW,GLOW,TAIL]:
		var base=super.surface(finish)
		if base.uv1_triplanar: base.uv1_scale*=scale_to_metres
		return base
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true; m.vertex_color_is_srgb=true
	if finish==WINDOW:
		m.metallic=.42; m.roughness=.13; m.clearcoat_enabled=true; m.clearcoat=.69
	elif finish==TAIL:
		m.resource_name="TailLight"
		m.albedo_color=Color("de5932"); m.metallic=.24; m.roughness=.29
	else:
		m.resource_name="PilotGlass"
		m.emission_enabled=true; m.emission=Color("8bffea"); m.emission_energy_multiplier=.52
	return m

func survey_head():
	# The actual live camera sits 8 mm ahead of the coated objective. There
	# must be no geometry in its cone, even when the vehicle rolls.
	var center=Vector3(0,.28,-.210)
	var out=Vector3.FORWARD
	turn(center,[Vector2(0,-.107),Vector2(.018,-.107),Vector2(.031,-.090),Vector2(.035,-.078),Vector2(.035,-.022),Vector2(.036,-.019),Vector2(.036,.008),Vector2(.033,.012),Vector2(.025,.012),Vector2(.025,0)],Color.WHITE,JADE,24,NOSE)
	for u in [-.082,-.068,-.054,-.040]:
		rod(center+out*u,center+out*(u+.004),.0366,SHADE,RUBBER,22)
	turn(center,[Vector2(.035,-.022),Vector2(.037,-.018),Vector2(.037,-.011),Vector2(.035,-.010)],Color.WHITE,ZINC,24,NOSE)
	turn(center,[Vector2(.030,.006),Vector2(.035,.012),Vector2(.035,.02),Vector2(.032,.023),Vector2(.022,.023),Vector2(.020,.019),Vector2(.020,.01)],Color.WHITE,RUBBER,28,NOSE)
	turn(center,[Vector2(.026,.022),Vector2(.026,.024),Vector2(.024,.024),Vector2(.024,.022)],OCHRE,METAL,32,NOSE)
	turn(center,[Vector2(.021,.014),Vector2(.019,.020),Vector2(.014,.023),Vector2(.011,.0238)],Color("245e72"),WINDOW,32,NOSE)
	turn(center,[Vector2(.011,.0238),Vector2(.007,.025),Vector2(0,.026)],Color("091c2a"),WINDOW,24,NOSE)
	rod(center+Vector3(.008,.009,-.023),center+Vector3(.008,.009,-.0245),.0019,Color.WHITE,GLOW)
	# Double cheek with two service lights, a pivot and the strain relief.
	for i in [-1,1]:
		var pivot=Vector3(.040*i,.28,-.155)
		rod(pivot-Vector3(.011*i,0,0),pivot+Vector3(.008*i,0,0),.016,Color.WHITE,RUBBER,16)
		stud(pivot+Vector3(.008*i,0,0),.73,Basis(Vector3.FORWARD,i*PI*.5))
		var diode=Vector3(.045*i,.273,-.196)
		soft(diode+Vector3(0,.004,.023),Vector3(.032,.047,.038),.012,CREAM,PAINT,NOSE,.005)
		rod(diode,diode+out*.006,.012,Color.WHITE,RUBBER,18)
		rod(diode+out*.006,diode+out*.007,.008,Color.WHITE,GLOW,16)
		for y in [-.014,.014]: box(diode+Vector3(.015*i,.003+y,.017),Vector3(.002,.003,.019),INK)
	tube([Vector3(0,.28,-.106),Vector3(.011,.282,-.087),Vector3(.027,.271,-.081),Vector3(.029,.246,-.077),Vector3(.022,.231,-.085)],.0044,Color.WHITE,RUBBER)

const CELL_SEAT=Vector3(0,.241,.046)
const RECESS=Color("2e3739")
const VENT=Color("161d22")

func chassis():
	# The motor cradle, split magnesium gearbox and a four-point battery
	# sled. The lugs below the rear rail physically register the D4 cell.
	soft(Vector3(0,.088,0),Vector3(.097,.039,.142),.038,SHADE,RUBBER)
	soft(Vector3(0,.116,0),Vector3(.124,.052,.175),.034,Color.WHITE,IRON,Basis.IDENTITY,.011)
	soft(Vector3(0,.151,0),Vector3(.119,.032,.146),.038,SHADE,ZINC)
	soft(Vector3(0,.168,0),Vector3(.114,.016,.146),.03,Color.WHITE,RUBBER)
	soft(Vector3(0,.199,.011),Vector3(.154,.047,.233),.036,Color.WHITE,JADE,Basis.IDENTITY,.012)
	soft(Vector3(0,.217,.011),Vector3(.158,.009,.237),.026,CREAM,PAINT)
	soft(Vector3(0,.225,.011),Vector3(.162,.014,.236),.021,Color.WHITE,IRON)
	# Rear lamp cluster, back-out protection and the service plate.
	casting(Vector3(0,.191,.126),Vector3(.124,.041,.018),.013,RUBBER)
	casting(Vector3(0,.191,.135),Vector3(.083,.027,.004),.009,JADE)
	for i in range(-3,4):
		box(Vector3(.009*i,.191,.138),Vector3(.005,.015,.003),VENT)
	casting(Vector3(0,.128,.087),Vector3(.063,.037,.012),.006,ZINC)
	casting(Vector3(0,.128,.094),Vector3(.048,.031,.005),.005,RUBBER)
	for x in [-1.,1.]:
		rod(Vector3(x*.01,.128,.096),Vector3(x*.01,.128,.098),.005,Color.WHITE,COPPER,14)
		casting(Vector3(x*.05,.19,.135),Vector3(.011,.022,.008),.005,TAIL)
		soft(Vector3(.076*x,.2,.012),Vector3(.008,.031,.154),.003,CREAM,PAINT)
		for i in range(-3,4):
			box(Vector3(.08*x,.198,.022+i*.013),Vector3(.002,.018,.006),VENT,PAINT,Basis(Vector3.RIGHT,.32))
		for z in [-.077,.099]:
			stud(Vector3(.073*x,.211,z),.4,Basis(Vector3.FORWARD,x*PI*.5))
		# Tie each of the two cheek lights back to the pivot fork.
		rod(Vector3(x*.031,.206,-.074),Vector3(x*.042,.275,-.159),.015,Color.WHITE,ZINC,14)
		rod(Vector3(x*.033,.22,-.089),Vector3(x*.04,.248,-.124),.017,Color.WHITE,RUBBER,14)
		rod(Vector3(x*.036,.26,-.147),Vector3(x*.043,.277,-.173),.012,Color.WHITE,IRON,14)
		casting(Vector3(x*.049,.191,-.094),Vector3(.032,.023,.024),.009,ORANGE)
	soft(Vector3(0,.232,-.076),Vector3(.121,.019,.064),.02,Color.WHITE,JADE)
	for x in [-1.,1.]:
		stud(Vector3(x*.048,.241,-.073),.36,Basis.IDENTITY)
	# A recessed rotary switch with one brass index.
	rod(Vector3(0,.24,-.072),Vector3(0,.244,-.072),.015,Color.WHITE,RUBBER,18)
	rod(Vector3(0,.244,-.072),Vector3(0,.249,-.072),.012,Color.WHITE,ORANGE,18)
	box(Vector3(0,.249,-.078),Vector3(.002,.001,.009),LIGHT)
	soft(CELL_SEAT-Vector3.UP*.009,Vector3(.204,.018,.171),.022,Color.WHITE,JADE)
	soft(CELL_SEAT-Vector3.UP*.002,Vector3(.155,.005,.136),.018,Color.WHITE,RUBBER)
	for i in range(-2,3):
		soft(CELL_SEAT+Vector3(.022*i,.0003,0),Vector3(.011,.003,.105),.005,RECESS,PAINT)
	for x in [-1.,1.]:
		var runner=CELL_SEAT+Vector3(.09*x,-.003,0)
		soft(runner,Vector3(.016,.006,.144),.007,Color.WHITE,ZINC)
		for z in [-1.,1.]:
			var seat=runner+Vector3(0,.002,z*.083)
			soft(seat,Vector3(.036,.018,.011),.004,Color.WHITE,ORANGE)
			rod(seat-Vector3.UP*.012,seat-Vector3.UP*.008,.013,SHADE,ZINC,16)
		for k in range(-1,2):
			box(runner+Vector3(0,.003,.031*k),Vector3(.012,.001,.015),OCHRE,METAL)
	survey_head()

func foot(index: int,leg: Dictionary):
	var hip: Vector3=leg.p
	var knuckle: Vector3=leg.q
	var joint: Vector3=leg.r
	var along=Vector3(joint.x,0,joint.z).normalized()
	var axle=along.cross(Vector3.UP)
	var direction=(joint-knuckle).normalized()
	var face=axle.cross(direction)
	var plate=Basis(axle,direction,face)
	var half=hip.lerp(knuckle,.5)
	bind_to(index)
	rod(hip,knuckle,.014,Color.WHITE,ZINC,14)
	rod(hip.lerp(half,.4),half,.022,Color.WHITE,RUBBER,16)
	rod(knuckle-axle*.031,knuckle+axle*.031,.024,Color.WHITE,IRON,20)
	for s in [-1.,1.]:
		rod(knuckle+axle*.029*s,knuckle+axle*.033*s,.019,Color.WHITE,ZINC,16)
		rod(knuckle+axle*.033*s,knuckle+axle*.034*s,.013,Color.WHITE,ORANGE,16)
		rod(knuckle+axle*.034*s,knuckle+axle*.036*s,.006,INK,METAL,6)
	bind_to(index+1)
	# A machined spine, external ram and the bent leading guard.
	rod(knuckle,joint,.014,Color.WHITE,RUBBER,14)
	soft(knuckle.lerp(joint,.35),Vector3(.046,.086,.039),.01,CREAM,PAINT,plate,.008)
	soft(knuckle.lerp(joint,.43)+face*.018,Vector3(.039,.082,.011),.005,Color.WHITE,JADE,plate)
	soft(knuckle.lerp(joint,.54)+face*.024,Vector3(.029,.021,.003),.001,Color.WHITE,ORANGE,plate,.001)
	for k in range(-1,2):
		box(knuckle.lerp(joint,.54)+face*.026+axle*(k*.008),Vector3(.003,.015,.001),INK,PAINT,plate*Basis(Vector3.BACK,.24))
	rod(knuckle.lerp(joint,.61),joint,.011,Color.WHITE,ZINC,16)
	rod(knuckle.lerp(joint,.79),joint,.016,SHADE,RUBBER,16)
	for s in [-1.,1.]:
		rod(knuckle+axle*.023*s,knuckle.lerp(joint,.66)+axle*.018*s,.004,Color.WHITE,RUBBER)
		rod(knuckle.lerp(joint,.55)+axle*.018*s,joint+axle*.019*s,.0034,Color.WHITE,ZINC)
	stud(knuckle.lerp(joint,.294)+face*.023,.46,plate*FACE)
	bind_to(index+2)
	rod(joint-axle*.024,joint+axle*.024,.013,Color.WHITE,JADE,14)
	for s in [-1.,1.]:
		rod(joint+axle*.024*s,joint+axle*.026*s,.008,Color.WHITE,ZINC,12)
		rod(joint+axle*.026*s,joint+axle*.027*s,.005,INK,METAL,6)
	var shoe=Basis(axle,Vector3.UP,-along)
	var sole=joint+along*.021-Vector3.UP*joint.y
	soft(sole+Vector3.UP*.011,Vector3(.06,.018,.089),.022,Color.WHITE,RUBBER,shoe)
	soft(sole+Vector3.UP*.022,Vector3(.052,.014,.078),.018,Color.WHITE,IRON,shoe)
	soft(sole+Vector3.UP*.026+along*.021,Vector3(.046,.009,.027),.012,Color.WHITE,ORANGE,shoe)
	for k in range(-2,3):
		box(sole+Vector3.UP*.002+along*.014*k,Vector3(.042,.004,.008),INK,PAINT,shoe)

class Trot:
	var rig: Skeleton3D
	var knees=[]
	var previous=Vector3.INF
	var last_yaw=0.
	var stride=Vector3.ZERO
	var steering=0.
	var phase=0.
	var planted=false
	var lenses: MeshInstance3D
	var glass=-1
	var off: StandardMaterial3D
	var tail=-1
	var call: StandardMaterial3D

	func sounding(alarm: bool,clock: float):
		# Same source as the motor alarm. Only the operator's active rig
		# carries the slow amber pulse, never the shared inventory mesh.
		if tail<0: return
		if alarm:
			call.emission_energy_multiplier=1.53+.79*sin(7.85*clock)
			if lenses.get_surface_override_material(tail)!=call: lenses.set_surface_override_material(tail,call)
		elif lenses.get_surface_override_material(tail):
			lenses.set_surface_override_material(tail,null)

	func lit(on: bool):
		if glass<0: return
		var next=null if on else off
		if lenses.get_surface_override_material(glass)!=next:
			lenses.set_surface_override_material(glass,next)

	func measure(start: int):
		var rest=[]
		for i in [0,start,start+1,start+2]:
			rest.append(rig.transform*rig.get_bone_global_rest(i))
		var p=rest[1].origin
		var q=rest[2].origin
		var r=rest[3].origin
		var chord=(r-p).normalized()
		var frames=[]
		for t in rest: frames.append(t.basis.orthonormalized())
		knees.append({"first":start,"p":p,"q":q,"r":r,"frames":frames,"a":p.distance_to(q),"b":q.distance_to(r),
			"axis":chord,"bend":(q-p).slide(chord).normalized()})

	# Solve the elbow from the two measured casting lengths; rotate the
	# pastern back by the same amount to keep the tread flat through a turn.
	func place(leg: Dictionary,target: Vector3):
		var chord: Vector3=target-leg.p
		var direction=chord.normalized()
		var d=clampf(chord.length(),absf(leg.a-leg.b)+.0001,leg.a+leg.b-.0001)
		var a=(d*d+leg.a*leg.a-leg.b*leg.b)/(2.*d)
		var height=sqrt(maxf(0.,leg.a*leg.a-a*a))
		var knee: Vector3=leg.p+direction*a+Quaternion(leg.axis,direction)*leg.bend*height
		var up=Basis(Quaternion((leg.q-leg.p).normalized(),(knee-leg.p).normalized()))*leg.frames[1]
		var low=Basis(Quaternion((leg.r-leg.q).normalized(),(leg.p+direction*d-knee).normalized()))*leg.frames[2]
		rig.set_bone_pose_rotation(leg.first,(leg.frames[0].transposed()*up).get_rotation_quaternion())
		rig.set_bone_pose_rotation(leg.first+1,(up.transposed()*low).get_rotation_quaternion())
		rig.set_bone_pose_rotation(leg.first+2,(low.transposed()*leg.frames[3]).get_rotation_quaternion())

	func fold():
		for leg in knees:
			place(leg,Vector3(signf(leg.r.x)*.124,.078,signf(leg.r.z)*.137))

	func settle():
		for leg in knees: place(leg,leg.r+Vector3.UP*.01)

	func advance(actor: Node3D,delta: float,speed: float):
		if delta<=0.: return
		var motion=Vector3.ZERO
		var turn=0.
		if previous.is_finite() and previous.distance_to(actor.position)<.25:
			motion=actor.basis.transposed()*(actor.position-previous); motion.y=0.
			motion=motion.normalized()*clampf(speed/1.6,0.,1.)
			turn=clampf(wrapf(actor.rotation.y-last_yaw,-PI,PI)/(.8*delta),-1.,1.)
		previous=actor.position; last_yaw=actor.rotation.y
		stride=stride.move_toward(motion,delta*10.)
		steering=move_toward(steering,turn,delta*9.)
		var effort=maxf(stride.length(),absf(steering)*.5)
		if effort<=.001 and planted: return
		planted=effort<=.001
		phase=fmod(phase+TAU*delta*lerpf(1.85,5.4,effort),TAU)
		for j in 4:
			var leg=knees[j]
			var t=phase+(PI if j in [0,3] else 0.)
			var step=stride+Vector3.UP.cross(leg.r)*(steering*2.3)
			var lift=maxf(0.,-sin(t))*.034*effort
			place(leg,leg.r+step.limit_length()*(cos(t)*.059)+Vector3.UP*(.010+lift))

static func assemble(model: Node3D,lib) -> Trot:
	var drive=Trot.new()
	var asset=lib.instantiate("neighborhood/spiderbot")
	# Imported rigid attachments have not yet followed their bones when
	# the model is still on the workbench or in a packed inventory. Fit
	# the bind pose itself: 70.44 mm neck, axle 120.36 mm up the chassis.
	var rig=asset.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var pivot=rig.get_bone_global_rest(0)
	var metres=.07044/pivot.origin.distance_to(rig.get_bone_global_rest(1).origin)
	rig.get_parent().remove_child(rig)
	for old in rig.get_children(): old.free()
	asset.free()
	rig.transform=Transform3D(Basis.IDENTITY*metres,Vector3(0,.12036,0))*pivot.orthonormalized().affine_inverse()
	model.add_child(rig)
	drive.rig=rig
	for i in HIPS: drive.measure(i)
	if not hull:
		var shell=new()
		shell.pose=rig.transform.affine_inverse()
		shell.scale_to_metres=rig.transform.basis.x.length()
		shell.chassis()
		for leg in drive.knees: shell.foot(leg.first,leg)
		hull=shell.bake()
	var skin=MeshInstance3D.new()
	skin.name="ServiceShell"; skin.mesh=hull
	skin.skeleton=NodePath(".."); skin.skin=rig.create_skin_from_rest_transforms()
	skin.extra_cull_margin=.015
	rig.add_child(skin)
	drive.lenses=skin
	for i in hull.get_surface_count():
		var lamp=hull.surface_get_material(i)
		if lamp.resource_name=="TailLight":
			drive.tail=i
			drive.call=lamp.duplicate()
			drive.call.emission_enabled=true
			drive.call.emission=Color("ff7627")
		if lamp.resource_name=="PilotGlass":
			drive.glass=i
			if not unlit:
				unlit=lamp.duplicate()
				unlit.emission_enabled=false
				unlit.albedo_color=Color("426366")
			drive.off=unlit
	drive.settle()
	return drive

static func portable(lib) -> Node3D:
	var model=Node3D.new(); model.name="FoldedWalker"
	var stance=assemble(model,lib)
	stance.fold(); stance.lit(false)
	return model

static func wreck(pieces: Node3D):
	# The fallen left cheek unclips. The two punched covers expose the
	# four original short copper runs between the sled and the floor.
	for i in 2:
		var part=pieces.get_node("CrackedShellA" if i==0 else "CrackedShellB")
		var shell=preload("res://scripts/campaign/casting_surface.gd").new()
		shell.soft(Vector3.ZERO,Vector3(.104,.009,.123),.015,CREAM,shell.PAINT)
		shell.soft(Vector3(0,.004,0),Vector3(.094,.008,.108),.014,Color.WHITE,shell.JADE)
		for k in range(-2,3):
			shell.box(Vector3(0,.008,k*.013),Vector3(.061,.001,.006),VENT)
		for sign_x in [-1.,1.]:
			shell.stud(Vector3(.036*sign_x,.007,.042),.36,Basis.IDENTITY)
			shell.box(Vector3(.035*sign_x,-.008,.018),Vector3(.008,.014,.042),SHADE,shell.ZINC)
		shell.tube([Vector3(.046,.01,-.024),Vector3(.023,.01,-.009),Vector3(.03,.01,.001),Vector3(.011,.01,.018)],.0015,INK,shell.RUBBER)
		part.mesh=shell.bake(); part.material_override=null
		part.position=Vector3(-.066,.068,-.009) if i==0 else Vector3(.115,.029,.03)
		part.rotation=Vector3(.09,-.13,.84) if i==0 else Vector3(0,-.24,.058)
