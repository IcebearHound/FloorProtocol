extends CharacterBody3D
## Host-driven physical locomotion; staff_avatar only supplies the visual rig.
var travel_speed=1.6
var avatar
var navigator=preload("res://scripts/campaign/residential_navigation.gd").new()
var moving=false:
	set(value):
		moving=value
		if is_instance_valid(avatar): avatar.moving=value
var can_jump=true
var hopping=false
var hop_cooldown=0.0
const HOP_HEIGHT=1.15

func no_vault(node: Node) -> bool:
	while is_instance_valid(node):
		if node.get_meta("vault_fence",false) or node.get_meta("npc_no_vault",false): return true
		var tag=str(node.name).to_lower()
		if "fence" in tag or "guardrail" in tag or tag=="compound": return true
		node=node.get_parent()
	return false

func try_hop(direction: Vector3) -> bool:
	if not can_jump or hopping or hop_cooldown>0 or not is_on_floor() or direction.length()<.01: return false
	var motion=direction.normalized()*.65
	var obstacle=KinematicCollision3D.new()
	if not test_move(global_transform,motion,obstacle) or no_vault(obstacle.get_collider()): return false
	var raised=global_transform
	if test_move(raised,Vector3.UP*HOP_HEIGHT): return false
	raised.origin.y+=HOP_HEIGHT
	if test_move(raised,motion): return false
	raised.origin+=motion
	var landing=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*(HOP_HEIGHT+.2),landing): return false
	var rise=HOP_HEIGHT+landing.get_travel().y
	if landing.get_normal().y<.65 or rise<.24 or rise>HOP_HEIGHT or no_vault(landing.get_collider()): return false
	velocity.y=6.7; hopping=true; hop_cooldown=1.0
	return true
func build(skin: String):
	# Actor-layer membership lets moving doors sense this body. Players still
	# use mask 9, so this does not introduce player-versus-actor blocking.
	collision_layer=2; collision_mask=9; floor_snap_length=.3
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.radius=.26; shape.shape.height=1.68; shape.position.y=.87; add_child(shape)
	avatar=load("res://scripts/staff_avatar.gd").new(); add_child(avatar); avatar.build(true,3,skin)
func play_action(action: String,duration: float): avatar.play_action(action,duration)
func travel(c,goal: Vector3,delta: float):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_actor_motion",false) else null
	var waypoint=c.ORIGIN+navigator.waypoint(c,"pursuer",global_position-c.ORIGIN,goal-c.ORIGIN+Vector3.UP)
	if trace: trace.mark("motion/"+str(name)+"/ordinary_navigation")
	# A nearby elevated player can be reached over furniture without asking a
	# floor-only navigation island to project the player back onto the floor.
	if can_jump and global_position.distance_to(goal)<6 and absf(goal.y-global_position.y)<HOP_HEIGHT and c.game.clear_line(global_position+Vector3.UP*1.6,goal+Vector3.UP*1.6): waypoint=goal
	var toward=waypoint-global_position; toward.y=0
	var before=global_position
	var speed=minf(travel_speed,toward.length()/maxf(delta,.001))
	velocity=(toward.normalized()*speed if toward.length()>.02 else Vector3.ZERO)+Vector3.UP*(-.5 if is_on_floor() else maxf(-12,velocity.y-18*delta))
	hop_cooldown=maxf(0,hop_cooldown-delta)
	if hopping and is_on_floor() and velocity.y<=0: hopping=false
	try_hop(toward)
	if trace: trace.mark("motion/"+str(name)+"/ordinary_prepare_hop")
	if not hopping: step_up(delta)
	if trace: trace.mark("motion/"+str(name)+"/ordinary_step")
	move_and_slide()
	if trace: trace.mark("motion/"+str(name)+"/ordinary_slide")
	c.compound_gates.contact(self)
	if trace: trace.mark("motion/"+str(name)+"/ordinary_gate_contact")
	var traveled=global_position-before; traveled.y=0; moving=traveled.length()>.002
	if is_instance_valid(avatar): avatar.locomotion="jump" if hopping else "run" if travel_speed>3.2 and moving else "walk" if moving else "idle"
	if moving: rotation.y=atan2(traveled.x,traveled.z)
func step_up(delta: float):
	if not is_on_floor(): return
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001 or not test_move(global_transform,motion): return
	var raised=global_transform
	if test_move(raised,Vector3.UP*.24): return
	raised.origin.y+=.24; motion=motion.normalized()*.25
	if test_move(raised,motion): return
	raised.origin+=motion; var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*.29,hit) or hit.get_normal().y<.99: return
	var rise=.24+hit.get_travel().y
	if rise>=.015 and rise<=.24: global_position=raised.origin+hit.get_travel()+Vector3.UP*.002
