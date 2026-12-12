extends CharacterBody3D
const STEP_HEIGHT=.26
const GRAVITY=18.0
const JUMP_SPEED=3.2 # Approximately 0.30 m at 60 Hz.
var jump_buffer=0.0
var coyote_time=0.0
var jump_cooldown=0.0
var step_supported=false
var visual: Node3D
var skeleton: Skeleton3D
var light: SpotLight3D
var area: Area3D
var phase=0.0
var gait=0.0
var rest_rotations={}
var ready_to_restore=true
var safe=Vector3.ZERO
func build():
	collision_layer=2; collision_mask=9; floor_snap_length=.28; floor_constant_speed=true
	var lib=preload("res://scripts/asset_library.gd").new(); visual=lib.instantiate("neighborhood/spiderbot"); visual.name="SpiderBotAsset"; add_child(visual)
	var b=lib.bounds(visual); var factor=.44/b.size.x; visual.scale*=factor; visual.position-=Vector3(b.get_center().x,b.position.y,b.get_center().z)*factor
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var material=mesh.get_active_material(surface)
			if material is StandardMaterial3D:
				material=material.duplicate(); material.albedo_color=Color("263638") if "Dark" in material.resource_name else Color("aab7af"); material.metallic=.35; material.roughness=.65; mesh.set_surface_override_material(surface,material)
	var bones=visual.find_children("*","Skeleton3D",true,false)
	if not bones.is_empty():
		skeleton=bones[0]
		for i in [3,4,7,8,11,12,15,16]: rest_rotations[i]=skeleton.get_bone_pose_rotation(i)
	var shape=CollisionShape3D.new(); shape.name="Chassis"; shape.shape=CapsuleShape3D.new(); shape.shape.radius=.19; shape.shape.height=.39; shape.position.y=.205; add_child(shape)
	area=Area3D.new(); area.name="Interaction"; area.position.y=.2; area.collision_layer=4; area.collision_mask=0; area.set_meta("campaign_target","spiderbot"); area.set_meta("title","SpiderBot · 检修机器狗"); add_child(area)
	shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.52,.42,.52); area.add_child(shape)
	light=SpotLight3D.new(); light.name="InspectionLamp"; light.position=Vector3(0,.28,-.19); light.spot_range=9; light.spot_angle=48; light.light_energy=1.6; light.light_color=Color("bbd0c1"); light.shadow_enabled=true; add_child(light)
	var lens=MeshInstance3D.new(); lens.name="Lens"; lens.mesh=SphereMesh.new(); lens.mesh.radius=.025; lens.mesh.height=.05; lens.position=Vector3(0,.28,-.21)
	var material=StandardMaterial3D.new(); material.albedo_color=Color("263b36"); material.metallic=.8; material.roughness=.18; lens.material_override=material; add_child(lens)
	var mount=MeshInstance3D.new(); mount.name="OpticalBracket"; mount.mesh=BoxMesh.new(); mount.mesh.size=Vector3(.045,.045,.15); mount.position=Vector3(0,.28,-.135); mount.material_override=material; add_child(mount)
func animate(delta: float,speed: float):
	gait=move_toward(gait,clampf(speed/1.5,0,1),delta*5); phase+=delta*9*maxf(.3,gait)
	if not skeleton: return
	for i in 4:
		var wave=sin(phase+(PI if i in [0,3] else 0)); var upper=[3,7,11,15][i]; var lower=[4,8,12,16][i]
		skeleton.set_bone_pose_rotation(upper,rest_rotations[upper]*Quaternion(Vector3.UP,wave*.14*gait))
		skeleton.set_bone_pose_rotation(lower,rest_rotations[lower]*Quaternion(Vector3.RIGHT,maxf(0,wave)*.18*gait))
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
	velocity=forward.limit_length()*1.6+Vector3.UP*(-.5 if grounded() else maxf(-12,velocity.y-GRAVITY*delta))
	if jump_buffer>0 and coyote_time>0 and jump_cooldown<=0:
		velocity.y=JUMP_SPEED; jump_buffer=0; coyote_time=0; jump_cooldown=.45
	jump_buffer=maxf(0,jump_buffer-delta)
	step_supported=step(delta)
	if step_supported: velocity.y=0
	else: move_and_slide()
	var distance=global_position-before; distance.y=0; animate(delta,distance.length()/maxf(delta,.001))
