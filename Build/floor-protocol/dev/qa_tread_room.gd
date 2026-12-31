extends SceneTree
## Local and replicated footsteps share the same real collision surface.
## --headless suppresses the music engine, not the production effect pools.
const Steps=preload("res://scripts/shoe_contact.gd")
class Walker extends CharacterBody3D:
	var target_pos=Vector3.ZERO
	var grounded=true
	var lift_riding=false
	var hidden=false
	var captured=false
	var traversing=false
	var downed=false
	var crouching=false
	var avatar={"locomotion":"walk"}
	var camera: Camera3D

class Stage extends Node3D:
	var local_player=Walker.new()
	var sound=preload("res://scripts/sound.gd").new()
	func clear_line(a: Vector3,b: Vector3):
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,9)).is_empty()

var checks=0
var errors=0
var game=Stage.new()
var other=Walker.new()
var room=Node3D.new()
var story={"map_kind":"home","map":room,"ORIGIN":Vector3.ZERO,"game":game,"public":{},"paused":false,"failure":false,"neighborhood_environment":{"weather":null}}

func _initialize(): call_deferred("run")
func check(success: bool,what: String):
	checks+=1
	if not success:
		errors+=1
		push_error(what)

func slab(parent: Node,at: Vector3,extent: Vector3):
	var floor_piece=StaticBody3D.new()
	parent.add_child(floor_piece)
	floor_piece.position=at
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=extent
	floor_piece.add_child(shape)

func run():
	root.add_child(game)
	game.add_child(room)
	game.add_child(game.local_player); game.add_child(other)
	game.sound.game=game
	game.add_child(game.sound)
	game.sound.set_process(false)
	game.sound.prepare_effect_pools()
	Steps.bank(game.sound.samples)
	var soil=Node3D.new(); soil.name="Ground"; room.add_child(soil)
	slab(soil,Vector3(0,-.1,0),Vector3(32,.2,40))
	slab(room,Vector3(32,-3.1,0),Vector3(24,.2,32))
	slab(room,Vector3(0,1,-2),Vector3(12,2,.1))
	await physics_frame; await physics_frame
	var shoes=Steps.new()
	var p=game.local_player
	check(Steps.surface(p,story)=="soil","bare ground is not pavement")
	for i in 60: shoes.local(p,story,0.,-.5,true)
	check(shoes.contacts==0,"holding sprint against a wall is silent")
	for i in 30: shoes.local(p,story,.10,-.5,false)
	check(shoes.contacts==2,"three metres produces two contacts")
	shoes.local(p,story,.0,-5.,false)
	check(shoes.contacts==3,"one contact on landing even without lateral movement")
	p.global_position=Vector3(32,-3,0)
	check(Steps.surface(p,story)=="vault","underground floor has its own tail")
	p.global_position=Vector3.ZERO
	var boots=Steps.new()
	for test in [[-1.,false,"walk",-23.],[-4.,false,"walk",-32.],[-6.,true,"crouch",-43.],[-1.,false,"run",-19.]]:
		other.crouching=test[1]; other.avatar.locomotion=test[2]
		other.position=Vector3(-1,0,test[0]); other.target_pos=other.position
		boots.peer(other,story)
		var start=game.sound.voice_serial
		for i in 20:
			other.position.x+=.1; other.target_pos=other.position
			boots.peer(other,story)
			if game.sound.voice_serial>start: break
		check(game.sound.voice_serial==start+1,"one remote footstep")
		if game.sound.voices.is_empty(): continue
		var sound=game.sound.voices.back()
		check(sound is AudioStreamPlayer3D and sound.bus=="SFX" and is_equal_approx(sound.volume_db,test[3]),"wall attenuation and gait: "+str(test))
		check(sound.stream==game.sound.samples["step_soil_"+str(boots.last_variant)] and sound.global_position.distance_to(other.global_position+Vector3.UP*.08)<.01,"position and take follow the shoe")
	var baseline=game.sound.voice_serial
	for i in 10:
		other.position.x+=1.5; other.target_pos=other.position
		boots.peer(other,story)
	check(game.sound.voice_serial==baseline,"no footsteps from a warp")
	for condition in ["hidden","captured","downed","lift_riding","traversing","airborne","paused","failure","distant","resync"]:
		other.position=Vector3(0,0,19 if condition=="distant" else -1)
		other.grounded=condition!="airborne"
		story.paused=condition=="paused"; story.failure=condition=="failure"
		if condition in ["hidden","captured","downed","lift_riding","traversing"]: other.set(condition,true)
		for i in 30:
			other.position.x+=.1; other.target_pos=other.position+Vector3.UP*(5. if condition=="resync" else 0.)
			boots.peer(other,story)
		check(game.sound.voice_serial==baseline,"remote contacts suppressed: "+condition)
		if condition in ["hidden","captured","downed","lift_riding","traversing"]: other.set(condition,false)
	# Follow a teammate in the vault, over thirty metres from our body.
	# A ray from the body crosses the slab, one from the relay does not.
	p.camera=Camera3D.new(); p.add_child(p.camera); p.camera.position=Vector3.UP*1.64
	var relay=Camera3D.new(); game.add_child(relay)
	relay.position=Vector3(32.,-1.36,1.); relay.make_current()
	other.avatar.locomotion="walk"
	other.position=Vector3(31.,-3.,0.); other.target_pos=other.position
	boots.peer(other,story)
	for i in 12:
		other.position.x+=.1; other.target_pos=other.position
		boots.peer(other,story)
	check(game.sound.voice_serial==baseline+1 and is_equal_approx(game.sound.voices.back().volume_db,-23.),"relay hears an unoccluded vault footstep")
	p.camera.make_current()
	for i in 18:
		other.position.x+=.1; other.target_pos=other.position
		boots.peer(other,story)
	check(game.sound.voice_serial==baseline+1,"release immediately restores the local footstep radius")
	game.queue_free()
	await process_frame
	print("TREAD_ROOM ",checks," checks; ",errors," failures")
	quit(1 if errors else 0)
