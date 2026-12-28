extends "res://dev/qa_five_day_continuous.gd"
## D1-01. Independent aisle marks in House A metres. After placing the
## fixture, approach, aim, interact, get up and walk using the real controller.
const PAIR="Armchair_15_001"
const CORNER="Armchair_17_001"
const AISLE={
	PAIR:Vector3(3.52,.49,3.704),
	CORNER:Vector3(3.24,.49,5.24),
	CORNER+"_4":Vector3(3.16,.49,5.401),
	"Chair_09":Vector3(4.76,.49,-8.5),
	"Chair_10":Vector3(-.56,.49,-8.185),
	"Chair_12":Vector3(-.68,.49,-9.5),
	"Chair_02":Vector3(3.8,.49,-1.44),
	"bed_01":Vector3(-4.52,3.82,.91),
}
var house: Node3D

func route():
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false; game.pointer.engaged=true
	house=c.map.get_node("Buildings/HouseA")
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESUME")=="D1-01":
		check(c.furniture.session(1).is_empty() and p.collision_mask==9 and p.grounded,"Continue restores a walking player, not the old session")
		check(house.to_local(p.position).distance_to(AISLE["Chair_12"])<1.1 and absf(p.position.y-.46)<.05,"Continue beside the patio chair")
		await walk_away("continued")
		return
	if not survey(): return
	for name in AISLE:
		if not await exercise(name,"clear",KEY_Q): return
		if not await exercise(name,"occupied",KEY_SPACE): return
	for name in [PAIR,CORNER+"_4","Chair_12"]:
		if not await exercise(name,"edge",KEY_Q): return
		if not await exercise(name,"jump",KEY_SPACE): return

func survey() -> bool:
	# Probe invalid starts around every cushion, chair and mattress. Check
	# the actual supporting mesh independently of the game's height window.
	var space=p.get_world_3d().direct_space_state
	var count=0
	for k in c.furniture.furniture:
		var item=c.furniture.furniture[k]
		if item.key!=k: continue
		for i in 32:
			var start=item.point+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32)*.2
			var at=c.furniture.exit_position(p,{"key":k,"exit":[start.x,start.y,start.z]})
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.07,at-Vector3.UP*.09,9))
			var surface=str(hit.collider.get_parent().name) if not hit.is_empty() else ""
			if start.distance_to(at)>2. or not c.residential_space.clear_position(c,at) or (surface not in ["Floor","Floor_01","Home_016"] and not surface.begins_with("PlantedTerrain")):
				return check(false,"%s sample %d landed at %s on %s"%[k,i,house.to_local(at),surface])
			count+=1
	return check(count>=22*32,"%d samples on the local walking surfaces"%count)

func exercise(name: String,mode: String,button: int) -> bool:
	var label=name+" "+mode
	var k="furniture_a02_"+name
	p.global_position=house.to_global(AISLE[name])
	p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	await step(12)
	var floor_pos=p.position
	await aim(c.targets[k])
	if mode=="edge":
		Input.action_press("forward"); await step(14); Input.action_release("forward")
		await aim(c.targets[k])
	elif mode=="jump":
		Input.action_press("jump"); await step(); Input.action_release("jump")
		await step(5); await aim(c.targets[k])
	if mode in ["edge","jump"] and not check(p.position.y>floor_pos.y+.3,label+": press above the floor"): return false
	if not check(c.furniture.furniture.get(c.aim(),{}).get("key")==k,label+": aim at physical seat"): return false
	var sit=KEY_Q if c.furniture.furniture[k].bed else KEY_E
	key(sit); key(sit,false)
	await step(60)
	if not check(c.furniture.session(1).get("key")==k and p.collision_mask==0,label+": pose owns the player"): return false
	var other: StaticBody3D
	if mode=="occupied":
		# A second capsule now fills the exact point stored before taking the seat.
		other=StaticBody3D.new(); other.collision_layer=2; c.map.add_child(other)
		var col=CollisionShape3D.new(); col.shape=CapsuleShape3D.new()
		col.shape.radius=.27; col.shape.height=1.72; other.add_child(col)
		other.global_position=floor_pos+Vector3.UP*.88
		await step(2)
	if name=="Chair_12" and mode=="edge":
		if not await save_checkpoint("resting"): return false
		var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		var xyz=saved.members[c.member_tokens[1]].position
		var feet=Vector3(xyz[0],xyz[1],xyz[2])
		if not check(absf(feet.y-floor_pos.y)<.05 and c.residential_space.clear_position(c,feet) and not c.furniture.session(1).is_empty(),"save standing coordinates without leaving the chair"): return false
	if mode=="edge": await capture_endpoint(name+"-seated")
	key(button,true,true); key(button,false,true)
	var landed=p.position
	if not check(c.furniture.session(1).is_empty() and c.furniture.available(k,c.public) and p.collision_mask==9 and p.target_pos==landed and p.last_safe==landed and p.velocity.is_zero_approx(),label+": one press releases the seat and restores collision"): return false
	await step(10)
	print("STAND ",label," from=",house.to_local(floor_pos)," to=",house.to_local(p.position))
	if not check(absf(p.position.y-floor_pos.y)<.05 and p.position.distance_to(floor_pos)<1.2 and p.grounded and c.residential_space.clear_position(c,p.position),label+": clear walking floor, not furniture, air or spawn"): return false
	if mode=="clear" and not check(floor_pos.distance_to(p.position)<.04,label+": original spot preserved"): return false
	if mode=="occupied" and not check(floor_pos.distance_to(p.position)>.54,label+": no overlap with neighbour"): return false
	if mode=="edge": await capture_endpoint(name+"-standing")
	var walked=await walk_away(label)
	if is_instance_valid(other): other.free()
	return walked

func walk_away(label: String) -> bool:
	var start=p.position
	for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		if not c.residential_space.valid_motion(c,start,start+dir*.3): continue
		p.yaw=atan2(-dir.x,-dir.z); p.pitch=0.
		Input.action_press("forward"); await step(10); Input.action_release("forward")
		if (p.position-start).dot(dir)>.21: return check(true,label+": walk away")
	return check(false,label+": cannot move after standing")
