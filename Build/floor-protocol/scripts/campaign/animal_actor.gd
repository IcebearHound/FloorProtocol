extends CharacterBody3D
const Rules=preload("res://scripts/campaign/companion_rules.gd")
var pet_id="dog"
var visual: Node3D
var animator: AnimationPlayer
var kind="dog"
var state="idle"
var animations={}
var navigator=preload("res://scripts/campaign/residential_navigation.gd").new()
var area: Area3D
var gesture_until=0.0
var needs_restore=true
var safe_position=Vector3.ZERO
func build(key: String):
	pet_id=key
	kind=Rules.species(key); collision_layer=2; collision_mask=9; floor_snap_length=.3
	var lib=preload("res://scripts/asset_library.gd").new()
	var asset_key={"dog":"neighborhood/dog","hound":"animals/dog","shepherd":"animals/german_shepherd"}[kind]
	visual=lib.instantiate(asset_key); visual.name="AnimalVisual"; add_child(visual)
	var b=lib.bounds(visual)
	# The source Group is scaled .01; skin inverse binds cancel it for vertices.
	# Static mesh AABBs include that scale twice, unlike the rendered skin.
	if kind=="shepherd": b=AABB(b.position*100,b.size*100)
	var scale_factor=({"dog":.64,"hound":.58,"shepherd":.72}[kind])/b.size.y
	visual.scale*=scale_factor; visual.position-=Vector3(b.get_center().x,b.position.y,b.get_center().z)*scale_factor
	# DogGlb's rest mesh bounds include the 2.3093545 metarig scale twice;
	# its skinned vertices include it once. Compensate only the visual scale.
	if kind=="dog": visual.scale*=2.3093545
	visual.rotation.y=0 if kind=="shepherd" else PI # Locomotion faces +Z.
	if kind=="shepherd": visual.position=-(visual.basis*Vector3(b.get_center().x,b.position.y,b.get_center().z))
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if not mat is StandardMaterial3D: continue
			mat=mat.duplicate(); mat.roughness=1.0 if kind=="shepherd" else .9; mat.metallic=0
			if kind=="dog": mat.albedo_texture=load("res://assets/library/neighborhood/dog/BlackDog.png"); mat.albedo_color=Color.WHITE
			mesh.set_surface_override_material(i,mat)
	var players=visual.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		animator=players[0]
		for library_name in animator.get_animation_library_list():
			var library=animator.get_animation_library(library_name).duplicate(true); animator.remove_animation_library(library_name); animator.add_animation_library(library_name,library)
		animations={"idle":"Dog1_Idle","walk":"Dog1_Walk","run":"Dog1_Run","sit":"Dog1_Sit","happy":"Dog1_Idle_Tail_Wag"} if kind=="dog" else {"idle":"iddle","walk":"walk","run":"run","sit":"iddle","happy":"walksent"}
		if kind=="shepherd": animations={"idle":"idle","walk":"walk","run":"run","sit":"idle","happy":"happy"}
		for animation in animations.values():
			if animator.has_animation(animation): animator.get_animation(animation).loop_mode=Animation.LOOP_LINEAR
	var shape=CollisionShape3D.new(); shape.name="BodyShape"; shape.shape=CapsuleShape3D.new(); shape.shape.radius=.18; shape.shape.height=.52; shape.position.y=.28; add_child(shape)
	area=Area3D.new(); area.name="Interaction"; area.collision_layer=4; area.collision_mask=0; area.position.y=.35; add_child(area)
	shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.5,.7,1.0); area.add_child(shape)
	area.set_meta("campaign_target","pet_"+pet_id)
	area.set_meta("title",Rules.nickname(pet_id)+(" · 德国牧羊犬" if kind=="shepherd" else " · 寄养犬"))
	pose("idle",0)
func pose(next: String,_dt: float):
	state=next
	if animator and animator.has_animation(animations.get(next,"")):
		var clip=animations[next]
		if animator.current_animation!=clip: animator.play(clip,.18)
		animator.speed_scale=1.0
func step_up(delta: float):
	if not is_on_floor(): return
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001 or not test_move(global_transform,motion): return
	var raised=global_transform
	if test_move(raised,Vector3.UP*.28): return
	raised.origin.y+=.28; motion=motion.normalized()*.25
	if test_move(raised,motion): return
	raised.origin+=motion
	var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*.32,hit) or hit.get_normal().y<.99: return
	var rise=.28+hit.get_travel().y
	if rise>=.015 and rise<=.28: global_position=raised.origin+hit.get_travel()+Vector3.UP*.002
func rest(delta: float):
	velocity=Vector3(0,-.5 if is_on_floor() else maxf(-12,velocity.y-18*delta),0)
	if preload("res://scripts/player_motion_guard.gd").idle_supported(self): velocity.y=0
	else: move_and_slide()
func travel(chapter,goal: Vector3,delta: float):
	var before=global_position
	var waypoint=chapter.ORIGIN+navigator.waypoint(chapter,"companion_"+pet_id,global_position-chapter.ORIGIN,goal-chapter.ORIGIN+Vector3.UP)
	var toward=waypoint-global_position; toward.y=0
	var speed=3.6 if global_position.distance_to(goal)>5 else 2.1
	speed=minf(speed,toward.length()/maxf(delta,.001))
	var movement=toward.normalized() if toward.length()>.02 and global_position.distance_to(goal)>1.3 else Vector3.ZERO
	if movement==Vector3.ZERO: rest(delta)
	else:
		velocity=movement*speed+Vector3.UP*(-.5 if is_on_floor() else maxf(-12,velocity.y-18*delta))
		step_up(delta); move_and_slide()
	var traveled=global_position-before; traveled.y=0
	if traveled.length()>.005:
		rotation.y=lerp_angle(rotation.y,atan2(traveled.x,traveled.z),minf(1,delta*8))
		pose("run" if traveled.length()/maxf(delta,.001)>2.7 else "walk",delta)
	else: pose("idle",delta)
