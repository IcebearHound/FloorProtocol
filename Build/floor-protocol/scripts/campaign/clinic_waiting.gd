extends Node3D
## Two ordinary outpatients. The bench owns the footprint; these doubles
## have no collision, speaker, name tag, inventory or saved state.
const Seats=preload("res://assets/clinic_2013/survey.tres")
const Staff=preload("res://scripts/staff_avatar.gd")
const Ground=preload("res://scripts/campaign/home_footprints.gd")
const NAMES=["IntakeReader","DispensaryWait"]
const SKINS=["38_Female","15"]
const BOTH=3
const EAST=2

# A trading counter can stay open during a disturbance. In particular the
# D3 transfer, empty corridor feed and isolation ward are not public hours.
static func roster(view: Dictionary) -> int:
	var day=view.get("five_day",{})
	if day.is_empty(): return BOTH if int(view.day)<=2 else 0
	if day.get("failed",false): return 0
	var done=day.get("done",{})
	match day.get("event",""):
		"D1-01": return BOTH
		"D1-02": return 0 if done.has("parcel") else BOTH
		"D2-01": return EAST if done.has("real_label") else 0
		"D2-02": return 0 if done.has("coat") else EAST
	return 0

var index: int
var scheduled=false
var occupied=false
var observed=VisibleOnScreenNotifier3D.new()
var check_in=Timer.new()
var actor
var rig: Skeleton3D
var bones={}
var rest={}
var paper: MeshInstance3D
var copy_frame: Transform3D
var elbow_line: Vector3
var elapsed=0.
var looking=0.
var leaving=0.
var tick=0.

func install(lobby: Node3D,which: int):
	index=which
	name=NAMES[index]
	# Outer bays. Leave the tote, case notes and folded check jacket on
	# their own seats, and the transfer aisle on the other side of the desk.
	var row: Vector4=Seats.get_meta("outpatient_instances").waiting[0 if index==0 else 2]
	var frame=Basis(Vector3.UP,PI*.5*row.w)
	transform=Transform3D(frame,Vector3(row.x,row.y,row.z)+frame*Vector3(.655 if index==0 else -.655,0,0))
	lobby.add_child(self)
	set_process(false)
	observed.aabb=AABB(Vector3(-.34,-.04,-.28),Vector3(.68,1.62,.97))
	observed.screen_entered.connect(wake)
	observed.screen_exited.connect(sleep_pose)
	add_child(observed)
	check_in.wait_time=.32 if index==0 else .43
	check_in.timeout.connect(reconcile)
	add_child(check_in)

func shift(active: bool):
	if scheduled==active: return
	scheduled=active
	# A fresh map can start with the player already indoors. Later changes
	# wait for a cut away from this particular seat, in either direction.
	reconcile()

func nearby() -> bool:
	var camera=get_viewport().get_camera_3d()
	return camera and camera.global_position.distance_squared_to(global_position)<34.*34.

func reconcile():
	if scheduled!=occupied and not (observed.is_on_screen() and nearby()):
		occupied=scheduled
		if actor:
			actor.visible=occupied
			if paper: paper.visible=occupied
		if not occupied: sleep_pose()
	if occupied and not actor and nearby():
		fit()
		if observed.is_on_screen(): wake()
	if scheduled!=occupied or (occupied and not actor):
		if check_in.is_stopped(): check_in.start()
	else: check_in.stop()

func wake():
	if not occupied: return
	if not actor:
		if not nearby(): return
		fit()
	set_process(true)

func sleep_pose():
	set_process(false)
	tick=0.

# Use the existing fitted cinematic double, without creating a walk, combat
# or conversation mixer for a visitor who only sits in a single place.
func fit():
	actor=Staff.new()
	actor.name="Patient"
	add_child(actor)
	actor.build_double("cast/psx/Character_"+SKINS[index])
	actor.locomotion="seated"
	actor.scale=Vector3.ONE*(1.018 if index==0 else .98)
	actor.position=Vector3(0,-.3841,.002) if index==0 else Vector3(0,-.5059,.012)
	rig=actor.skeleton
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag=="": continue
		bones[tag]=i
		rest[tag]=joint(i)
	# Actual curved steel seat, not the box around the arms. Absolute
	# rotations in seat space leave the soles flat despite different shins.
	for side in ["left_","right_"]:
		rotate_from_rest(side+"thigh",Basis(Vector3.RIGHT,-1.514 if index==0 else -1.774))
		rotate_from_rest(side+"shin",Basis(Vector3.RIGHT,.025 if index==0 else .02))
		rotate_from_rest(side+"foot",Basis.IDENTITY)
	rotate_from_rest("spine",Basis(Vector3.RIGHT,.127 if index==0 else .113))
	if index==0: reading()
	else: resting()
	# Match the MultiMesh bench range. Dynamic additions are already
	# registered by the phone sensor, not part of the baked street.
	for part in find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end=32.
		part.visibility_range_end_margin=2.
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	ground_shoes()
	if index==1: east_bounce()
	perform(0.)

# The walking receiver deliberately skips seated people. These ankles
# stay planted; capture them once, in the ClinicFloor frame (y=0).
func ground_shoes():
	var marks=Ground.new()
	# A broad penumbra below the shins, then a sole and two small pressure
	# zones per foot. Keep the inner strip of terrazzo between shoes clear.
	marks.footprint(Vector3(0,0,.416),Vector3(.625,.077,.597),Ground.Moving.BODY)
	for side in ["left_","right_"]:
		var at=joint(bones[side+"foot"]).origin
		at.y=0.
		# The black boots turn out by 31 mm between heel and toe.
		var yaw=0. if index==0 else signf(at.x)*.16
		var along=Vector3.BACK.rotated(Vector3.UP,yaw)
		var span=Vector3(.207,.056,.356) if index==0 else Vector3(.224,.056,.325)
		marks.footprint(at+along*.074,span,Ground.Moving.SOLE,yaw)
		marks.footprint(at-along*.019,Vector3(.176,.05,.166),Ground.Moving.BODY,yaw)
		marks.footprint(at+along*(.166 if index==0 else .15),Vector3(.19,.05,.19),Ground.Moving.BODY,yaw)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=marks.poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,marks.poses[i])
		batch.set_instance_custom_data(i,Color(float(marks.shapes[i])/3.,0.,0.))
	var shade=ShaderMaterial.new()
	shade.shader=Ground.Moving.CONTACT
	shade.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	var receiver=MultiMeshInstance3D.new()
	receiver.name="ShoeContact"
	receiver.multimesh=batch
	receiver.transform=actor.transform.affine_inverse()
	receiver.visibility_range_end=16.
	receiver.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	Ground.fit(actor,receiver,shade,1)

# The poster is behind the east bench. Return a little warm light from
# the pharmacy side, leaving the print, its timing and its material alone.
func east_bounce():
	var bounce=SpotLight3D.new()
	bounce.name="PharmacyBounce"
	var source=Vector3(.62,1.49,.93)
	bounce.position=actor.transform.affine_inverse()*source
	bounce.basis=Basis.looking_at(Vector3(.03,1.10,.09)-source)
	bounce.shadow_enabled=false
	bounce.light_bake_mode=Light3D.BAKE_DISABLED
	bounce.light_volumetric_fog_energy=0.
	bounce.light_color=Color("fff0db")
	bounce.light_energy=.58
	bounce.light_specular=.105
	bounce.light_size=.32
	bounce.spot_angle=36.
	bounce.spot_range=1.67
	bounce.spot_attenuation=.75
	bounce.distance_fade_enabled=true
	bounce.distance_fade_begin=4.5
	bounce.distance_fade_length=3.
	actor.add_child(bounce)
	# Fitted after the street's lamp registry: follow the existing circuit.
	var strip=get_parent().get_node("CounterStrip")
	var follow=func(): bounce.visible=strip.visible
	strip.visibility_changed.connect(follow)
	follow.call()

func joint(id: int) -> Transform3D:
	return global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(id)

func rotate_from_rest(key: String,turn: Basis):
	var id: int=bones[key]
	var parent=joint(rig.get_bone_parent(id)).basis
	var local: Basis=parent.inverse()*turn*rest[key].basis
	rig.set_bone_pose_rotation(id,local.orthonormalized().get_rotation_quaternion())

# Single fit, not a per-frame IK solver. Flexion pole clears the ribs and
# the inner edge of the steel armrest. Preserve wrist roll down the cuff.
func reach(side: String,goal: Vector3,hand: Basis) -> Vector3:
	var upper=side+"arm"
	var lower=side+"forearm"
	var palm=side+"hand"
	var shoulder=joint(bones[upper]).origin
	var a: Vector3=rest[lower].origin-rest[upper].origin
	var b: Vector3=rest[palm].origin-rest[lower].origin
	var line=goal-shoulder
	var length=line.length()
	var along=line/length
	var run=(a.length_squared()-b.length_squared()+length*length)/(2.*length)
	var pole=Vector3(.48 if side=="left_" else -.48,-.79,-1.)
	var elbow=shoulder+along*run+pole.slide(along).normalized()*sqrt(maxf(0.,a.length_squared()-run*run))
	rotate_from_rest(upper,Basis(Quaternion(a.normalized(),(elbow-shoulder).normalized())))
	rotate_from_rest(lower,Basis(Quaternion((hand*b).normalized(),(goal-elbow).normalized()))*hand)
	rotate_from_rest(palm,hand)
	return elbow

func reading():
	var form=ShaderMaterial.new()
	form.shader=preload("res://shaders/clinic_work_copy.gdshader")
	form.set_shader_parameter("forms",preload("res://assets/neighborhood_life/clinic_forms.png"))
	var page=QuadMesh.new()
	page.size=Vector2(.298,.148)
	page.material=form
	paper=MeshInstance3D.new()
	paper.name="PatientCopy"
	paper.mesh=page
	paper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paper)
	# The printed face looks back at the reader. Fit the lower corners
	# between thumb and fingers on the glasses/green blouse costume.
	copy_frame=Transform3D(Basis(Vector3.RIGHT,.91),Vector3(0,.92,.384))
	var pinch=Basis(Vector3(-.11478,.07777,.99034),Vector3(.81988,-.55549,.13865),Vector3(.56091,.82788,0)).orthonormalized()
	var mirror=Basis.FLIP_X
	var left=reach("left_",copy_frame*Vector3(.167,-.155,.0077),copy_frame.basis*pinch)
	var right=reach("right_",copy_frame*Vector3(-.167,-.155,.0066),copy_frame.basis*mirror*pinch*mirror)
	elbow_line=(left+right)*.5
	for key in ["left_forearm","right_forearm"]:
		rest[key]=joint(bones[key])

func resting():
	# Leather jacket: one palm slightly further forward on the knee.
	var pad=Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT)
	var turn=Basis(Vector3.UP,.19)*pad
	reach("left_",Vector3(.113,.6766,.232),Basis(Vector3.RIGHT,.299)*turn)
	reach("right_",Vector3(-.122,.6768,.254),Basis.FLIP_X*Basis(Vector3.RIGHT,.32)*turn*Basis.FLIP_X)

func perform(delta: float):
	elapsed+=delta
	leaving=move_toward(leaving,0. if scheduled else 1.,delta*.74)
	var t=fposmod(elapsed+(.35 if index==0 else 3.8),8.75 if index==0 else 6.46)
	looking=smoothstep(3.24,3.97,t)*(1.-smoothstep(5.24,6.12,t))
	var tilt: float
	var yaw: float
	if index==0:
		# She follows two lines, lowers the sheet to listen, then resumes.
		var lower=maxf(looking,leaving)
		var swing=Basis(Vector3.RIGHT,.26*lower+.018*sin(elapsed*1.68))
		for key in ["left_forearm","right_forearm"]: rotate_from_rest(key,swing)
		paper.transform=Transform3D(swing*copy_frame.basis,elbow_line+swing*(copy_frame.origin-elbow_line))
		tilt=lerpf(.77+.031*sin(elapsed*2.53),.015,lower)
		yaw=lerpf(.105*sin(elapsed*2.16),.13,lower)
	else:
		# From the dispensary return to the amber number board at the stairs.
		tilt=lerpf(.28+.09*sin(elapsed*1.29),-.097,looking)
		yaw=lerpf(.46+.072*cos(elapsed*1.02),-.058,looking)
	tilt=lerpf(tilt,.045,leaving)
	yaw=lerpf(yaw,-.41 if index==0 else .52,leaving)
	var turn=Basis.from_euler(Vector3(tilt,yaw,.029*sin(elapsed*1.72)))
	rotate_from_rest("neck",Basis.IDENTITY.slerp(turn,.39))
	rotate_from_rest("head",turn)
	if actor.detailed_face:
		actor.clock+=delta
		actor.animate_eyes()

func _process(delta: float):
	tick+=delta
	if tick<.033: return
	var camera=get_viewport().get_camera_3d()
	if not camera or absf(camera.global_position.y-global_position.y)>3. or camera.global_position.distance_squared_to(global_position)>22.*22.:
		tick=-.24
		return
	perform(minf(.1,tick))
	tick=0.
