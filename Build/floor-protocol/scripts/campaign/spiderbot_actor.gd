extends CharacterBody3D
const STEP_HEIGHT=.26
const GRAVITY=18.0
const JUMP_SPEED=3.2 # Approximately 0.30 m at 60 Hz.
const DRIVE_SPEED=1.6
var jump_buffer=0.0
var coyote_time=0.0
var jump_cooldown=0.0
var step_supported=false
var visual: Node3D
var skeleton: Skeleton3D
var light: SpotLight3D
var area: Area3D
const Walker=preload("res://scripts/campaign/service_walker.gd")
var gait: Walker.Trot
var ready_to_restore=true
var safe=Vector3.ZERO
var shade: MultiMeshInstance3D
func build():
	collision_layer=2; collision_mask=9; floor_snap_length=.28; floor_constant_speed=true
	visual=Node3D.new(); visual.name="SpiderBotAsset"; add_child(visual)
	gait=Walker.assemble(visual,preload("res://scripts/asset_library.gd").new())
	skeleton=gait.rig
	footprint()
	var shape=CollisionShape3D.new(); shape.name="Chassis"; shape.shape=CapsuleShape3D.new(); shape.shape.radius=.19; shape.shape.height=.39; shape.position.y=.205; add_child(shape)
	area=Area3D.new(); area.name="Interaction"; area.position.y=.2; area.collision_layer=4; area.collision_mask=0; area.set_meta("campaign_target","spiderbot"); area.set_meta("title","SpiderBot · 检修机器狗"); add_child(area)
	shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.52,.42,.52); area.add_child(shape)
	light=SpotLight3D.new(); light.name="InspectionLamp"; light.position=Vector3(0,.28,-.241); light.spot_range=9; light.spot_angle=48; light.light_energy=1.6; light.light_color=Color("bbd0c1"); light.shadow_enabled=true; add_child(light)

func animate(delta: float,speed: float):
	gait.advance(self,delta,speed)
	# The low lamp cannot cast useful contact shadows beneath its own
	# housing. Keep the five soft occluders on the support plane only.
	shade.visible=absf(velocity.y)<.7
	if not shade.visible: return
	for i in 4:
		var leg=gait.knees[i]
		var local=skeleton.transform*skeleton.get_bone_global_pose(leg.first+2)
		var contact=Vector3(local.origin.x,0,local.origin.z)
		var strength=1.-smoothstep(.003,.034,local.origin.y-leg.r.y-.01)
		shade.multimesh.set_instance_transform(i+1,Transform3D(Basis.IDENTITY*(.16*strength+.008),contact+contact.normalized()*.019))

func footprint():
	var gradient=Gradient.new()
	gradient.colors=PackedColorArray([Color(0,0,0,.66),Color(0,0,0,.40),Color(0,0,0,0)])
	gradient.offsets=PackedFloat32Array([0.,.43,1.])
	var stain=GradientTexture2D.new()
	stain.width=64; stain.height=64; stain.fill=GradientTexture2D.FILL_RADIAL
	stain.fill_from=Vector2(.5,.5); stain.fill_to=Vector2(.5,0); stain.gradient=gradient
	var material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture=stain
	var plane=PlaneMesh.new(); plane.size=Vector2.ONE; plane.material=material
	shade=MultiMeshInstance3D.new(); shade.name="SoleContact"
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.multimesh=MultiMesh.new(); shade.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	shade.multimesh.mesh=plane; shade.multimesh.instance_count=5
	shade.multimesh.set_instance_transform(0,Transform3D(Basis.IDENTITY*.441,Vector3.ZERO))
	shade.position.y=.017
	add_child(shade)

func request_jump():
	if jump_cooldown<=0: jump_buffer=.15
func cancel_jump():
	jump_buffer=0; coyote_time=0; step_supported=false
func grounded() -> bool:
	return step_supported or is_on_floor()
func walkable_contact(at: Vector3,hit: KinematicCollision3D) -> bool:
	if hit.get_normal().y>=cos(floor_max_angle): return true
	# The capsule sweep owns support. At a rounded toe, confirm the tread
	# immediately inside that contact instead of treating its edge as a wall.
	var inward=Vector3(hit.get_position().x-at.x,0,hit.get_position().z-at.z).normalized()
	var tread=hit.get_position()+inward*.025
	var ray=PhysicsRayQueryParameters3D.create(Vector3(tread.x,at.y+STEP_HEIGHT+.01,tread.z),Vector3(tread.x,at.y-.12,tread.z),collision_mask)
	var ground=get_world_3d().direct_space_state.intersect_ray(ray)
	return not ground.is_empty() and ground.normal.y>=cos(floor_max_angle) and absf(ground.position.y-hit.get_position().y)<.08
func step(delta: float) -> bool:
	if not grounded() or velocity.y>0: return false
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001: return false
	var ascending=test_move(global_transform,motion)
	var lift=STEP_HEIGHT if ascending else 0.0
	var raised=global_transform
	if ascending and test_move(raised,Vector3.UP*lift): return false
	raised.origin.y+=lift
	if test_move(raised,motion): return false
	raised.origin+=motion
	var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*(STEP_HEIGHT+.03),hit): return false
	var rise=lift+hit.get_travel().y
	if absf(rise)>STEP_HEIGHT or (ascending and rise<.001): return false
	if not walkable_contact(raised.origin+hit.get_travel(),hit): return false
	if not ascending and rise>0:
		var clearance=global_transform
		if test_move(clearance,Vector3.UP*(rise+.002)): return false
		clearance.origin.y+=rise+.002
		if test_move(clearance,motion): return false
	var endpoint=raised; endpoint.origin+=hit.get_travel()+Vector3.UP*.002
	if test_move(endpoint,Vector3.ZERO,null,.0001,true): return false
	global_position=endpoint.origin
	return true
func drive(motion: Vector2,turn: float,delta: float):
	rotation.y=wrapf(rotation.y+turn*delta*1.8,-PI,PI)
	var forward=Vector3(motion.x,0,motion.y).rotated(Vector3.UP,rotation.y); var before=global_position
	jump_cooldown=maxf(0,jump_cooldown-delta)
	coyote_time=.10 if grounded() else maxf(0,coyote_time-delta)
	velocity=forward.limit_length()*DRIVE_SPEED+Vector3.UP*(-.5 if grounded() else maxf(-12,velocity.y-GRAVITY*delta))
	if jump_buffer>0 and coyote_time>0 and jump_cooldown<=0:
		velocity.y=JUMP_SPEED; jump_buffer=0; coyote_time=0; jump_cooldown=.45
	jump_buffer=maxf(0,jump_buffer-delta)
	step_supported=step(delta)
	if step_supported: velocity.y=0
	else: move_and_slide()
	var distance=global_position-before; distance.y=0; animate(delta,distance.length()/maxf(delta,.001))
