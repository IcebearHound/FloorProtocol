extends RefCounted
const Rules=preload("res://scripts/campaign/companion_rules.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
var c
var map_id=0
var animals={}
var keeper: Node3D
var butterflies=[]
func home(kind: String) -> Vector3:
	return c.map.to_local(Layout.companion_anchor(c,kind)) if Layout.active(c) else Rules.HOMES[kind]
func care_point(key: String,legacy: Vector3) -> Vector3:
	return c.map.to_local(Layout.anchor(c,"PetBoarding/"+key)) if Layout.active(c) else legacy
func care_yaw(key: String,legacy: float) -> float:
	if not c.map.has_node("Buildings/ParkLodges"): return legacy
	return c.map.get_node("PetBoarding/"+key).rotation.y
func reset(): map_id=0; animals.clear(); butterflies.clear()
func setup(chapter):
	c=chapter
	if c.map_kind!="home" or not is_instance_valid(c.map): return
	if map_id==c.map.get_instance_id(): return
	map_id=c.map.get_instance_id(); animals.clear(); butterflies.clear()
	if Layout.active(c) and c.game.authority:
		for kind in c.model.data.get("companions",{}):
			var pet=c.model.data.companions[kind]
			if pet.get("layout_revision","")!=Layout.REVISION:
				var at=home(kind); pet.position=[at.x,at.y,at.z]; pet.layout_revision=Layout.REVISION
		c.public.companions=c.model.public_view().get("companions",{})
	var previous=c.map.get_node_or_null("CompanionLife")
	if previous: c.map.remove_child(previous); previous.queue_free()
	var root=Node3D.new(); root.name="CompanionLife"; c.map.add_child(root)
	keeper=load("res://scripts/staff_avatar.gd").new(); keeper.name="PetKeeper"; root.add_child(keeper); keeper.build(false,0,"cast/psx/Character_30_Female")
	keeper.position=care_point("KeeperPosition",Vector3(-5.55,-6.4,-42.8))
	keeper.rotation.y=care_yaw("KeeperPosition",.4)
	for kind in Rules.KINDS:
		var animal=load("res://scripts/campaign/animal_actor.gd").new(); animal.name="Companion_"+kind; root.add_child(animal); animal.build(kind)
		var saved=c.public.get("companions",{}).get(kind,{})
		animal.position=Vector3(saved.position[0],saved.position[1],saved.position[2]) if not saved.is_empty() else home(kind)
		animal.rotation.y=float(saved.get("yaw",care_yaw(kind,0.))); animals[kind]=animal; c.targets["pet_"+kind]=animal.area
	var lib=preload("res://scripts/asset_library.gd").new()
	var cat=lib.place(root,"animals/cat",Vector3(-5.8,-6.40,-41.0),.34,1,care_yaw("Cat",.8),false); cat.name="PorchCat"
	cat.position=care_point("Cat",cat.position)
	for i in 3:
		var moth=lib.place(root,"animals/butterfly",Vector3(-1+i*.5,-5.2,-32.8),.16,0,0,false); moth.name="GardenButterfly"+str(i)
		for animation_player in moth.find_children("*","AnimationPlayer",true,false):
			var library=animation_player.get_animation_library("").duplicate(true); animation_player.remove_animation_library(""); animation_player.add_animation_library("",library)
			animation_player.get_animation("fly").loop_mode=Animation.LOOP_LINEAR; animation_player.play("fly")
		butterflies.append(moth)
func tick(delta: float):
	if not is_instance_valid(c) or not c.active or c.map_kind!="home": return
	setup(c)
	keeper.visible=c.public.stage=="home" and int(c.public.day)<=2
	if c.targets.has("pet_keeper"): c.targets.pet_keeper.collision_layer=4 if keeper.visible else 0
	for i in butterflies.size():
		var t=float(c.public.total_time)*.7+i*2; butterflies[i].position=care_point("Butterflies",Vector3(-1,-5.2,-32.8))+Vector3(cos(t)*.9,sin(t*1.7)*.18,sin(t)*.55)
	for kind in animals:
		var animal=animals[kind]; var pet=c.model.data.get("companions",{}).get(kind,{}) if c.game.authority else c.public.get("companions",{}).get(kind,{})
		animal.visible=not pet.is_empty() or (c.public.stage=="home" and c.public.day<=2)
		animal.area.collision_layer=4 if animal.visible and c.public.stage=="home" else 0
		if not animal.visible: continue
		if c.game.authority and animal.needs_restore:
			animal.global_position=c.residential_space.restore_position(c,animal.global_position,c.ORIGIN+home(kind))
			animal.safe_position=animal.global_position; animal.needs_restore=false
		if c.paused or c.failure:
			if animal.animator: animal.animator.speed_scale=0
			continue
		if not c.game.authority and not pet.is_empty():
			var target=Vector3(pet.position[0],pet.position[1],pet.position[2])
			animal.position=animal.position.lerp(target,minf(1,delta*12)); animal.rotation.y=lerp_angle(animal.rotation.y,float(pet.yaw),minf(1,delta*12)); animal.pose(str(pet.motion),delta); continue
		var leader=null
		if not pet.is_empty() and pet.mode=="follow" and c.public.stage=="home":
			for id in c.member_tokens:
				if c.member_tokens[id]==pet.leader and c.game.players.has(id): leader=c.game.players[id]; break
			if not leader: pet.mode="stay"; pet.leader=""
		if is_instance_valid(leader) and not leader.hidden and not leader.dev_flying and not leader.dev_noclip and float(pet.gesture_until)<=float(c.public.total_time):
			animal.travel(c,leader.global_position,delta)
		else:
			animal.rest(delta)
			animal.pose("happy" if not pet.is_empty() and float(pet.gesture_until)>float(c.public.total_time) else "sit",delta)
		if not pet.is_empty():
			if c.game.authority:
				if not c.residential_space.contains(c,animal.global_position):
					animal.global_position=animal.safe_position; animal.velocity=Vector3.ZERO; animal.navigator.selected=""
				elif animal.is_on_floor(): animal.safe_position=animal.global_position
			pet.position=[animal.position.x,animal.position.y,animal.position.z]; pet.yaw=animal.rotation.y; pet.motion=animal.state
