extends RefCounted
const Dream=preload("res://scripts/campaign/listener_dream.gd")
var dream: Dream
var c
var sleep_serial=-1.0
var sleeping=false
var sleep_camera: Camera3D
var sleep_fade: ColorRect
var sleep_layer: CanvasLayer
var saved_ui_visible=true
var nightmare: Node3D
var bedside_bounce: OmniLight3D
var saved_avatars={}
var saved_camera=Transform3D.IDENTITY
var source_camera=Transform3D.IDENTITY
func reset():
	finish_sleep()
func tick(_delta: float):
	var scene=c.public.get("sleep_scene",{})
	if scene.has("safe07_points") and not scene.safe07_points.has(str(c.game.local_player.peer_id)):
		if sleeping: finish_sleep()
		return
	var age=float(c.public.total_time)-float(scene.get("started",-100))
	if not scene.is_empty() and age>=0 and age<float(scene.duration):
		if not sleeping or sleep_serial!=float(scene.serial): start_sleep(scene)
		sleep_frame(scene,age)
	elif sleeping: finish_sleep()
func start_sleep(scene: Dictionary):
	finish_sleep(); sleeping=true; sleep_serial=float(scene.serial); saved_avatars.clear()
	c.close_panel(); c.actions.finish(); c.game.ui_block=true; c.game.pointer.suspend()
	var p=c.game.local_player; source_camera=p.camera.global_transform; saved_camera=p.camera.transform
	saved_ui_visible=c.ui.visible; c.ui.hide()
	sleep_camera=Camera3D.new(); sleep_camera.near=.04; sleep_camera.far=240; sleep_camera.fov=74; sleep_camera.environment=c.environment; c.add_child(sleep_camera); sleep_camera.global_transform=source_camera; sleep_camera.current=true
	sleep_layer=CanvasLayer.new(); sleep_layer.layer=120; c.add_child(sleep_layer)
	sleep_fade=ColorRect.new(); sleep_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); sleep_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE; sleep_fade.color=Color(0,0,0,0); sleep_layer.add_child(sleep_fade)
	if DisplayServer.get_name()!="headless" and not p.dev_third_person and Dream.first_sleep(c.public,scene):
		dream=Dream.new()
		dream.begin(c,sleep_camera,sleep_fade)
	c.game.sound.effect("cloth",-24)
func bed_point(p) -> Vector3:
	if c.map_kind=="intake" and c.public.get("sleep_scene",{}).has("safe07_points"): return c.safe07.sleep_point(p)
	if c.Layout.active(c):
		var house=c.Layout.house_node(c,c.Layout.assignment(c,p.peer_id).house)
		var visual=c.map.get_node("Buildings/"+str(house.get_meta("visual_building")))
		var assigned=c.Layout.assignment(c,p.peer_id)
		var bed=visual.get_node_or_null("bed_0"+str(int(assigned.get("room",int(assigned.slot)%3))+1)) as MeshInstance3D
		if bed:
			var bounds=bed.global_transform*bed.mesh.get_aabb(); var center=bounds.get_center()
			var occupants=[]
			for peer in c.game.players:
				if int(c.Layout.assignment(c,peer).room)==int(assigned.room): occupants.append(int(peer))
			occupants.sort()
			var offset=(occupants.find(int(p.peer_id))-(occupants.size()-1)*.5)*.46
			return Vector3(center.x,bounds.position.y+.92,center.z+offset)
	var key=c.Layout.scoped(c.Layout.assignment(c,p.peer_id).house,"bed") if c.Layout.active(c) else "sleep"
	var station=c.targets.get(key,c.targets.get("sleep"))
	return station.global_position+Vector3(0,.30,0) if is_instance_valid(station) else p.global_position+Vector3.UP*.6
func pose(p) -> bool:
	if not sleeping: return false
	var scene=c.public.get("sleep_scene",{}); var age=float(c.public.total_time)-float(scene.get("started",0))
	if scene.has("safe07_points") and not scene.safe07_points.has(str(p.peer_id)): return false
	if age<0 or age>=float(scene.get("duration",0)): return false
	if not saved_avatars.has(p.peer_id): saved_avatars[p.peer_id]={"transform":p.avatar.transform,"top_level":p.avatar.top_level,"visible":p.avatar.visible}
	var settle=smoothstep(.25,2.0,age)
	p.avatar.set_meta("sleep_pose",true)
	p.velocity=Vector3.ZERO; p.avatar.moving=false; p.avatar.top_level=true; p.avatar.visible=true; p.avatar.locomotion="sleep" if age>1.4 else "seated"
	var bed=bed_point(p)
	# Shared beds have close visual poses. Hide nearby sleeping bodies only in
	# the local first-person sleep shot, where their shoulders clip the lens.
	if not c.game.local_player.dev_third_person and bed.distance_to(bed_point(c.game.local_player))<1.15: p.avatar.visible=false
	# At SAFE-07 the pillows are north of the bed centres, unlike the
	# residential beds. The resting body and the lens use the same axis.
	var axis=Basis.IDENTITY if scene.has("safe07_points") else Basis(Vector3.UP,PI*.5)
	p.avatar.global_position=p.global_position.lerp(bed+axis.z*.88,settle)
	p.avatar.global_basis=axis*Basis(Vector3.RIGHT,-PI*.5*settle)
	if p.local: p.arm_motion.conceal(); p.lamp.visible=false
	return true
func sleep_frame(scene: Dictionary,t: float):
	c.ui.hide()
	var p=c.game.local_player; var bed=bed_point(p)
	var axis=Vector3.BACK if scene.has("safe07_points") else Vector3.RIGHT
	var position=bed+Vector3.UP*.19-axis*.8
	var up=Vector3.FORWARD if scene.has("safe07_points") else axis
	var target=Transform3D(Basis.looking_at((Vector3.UP+axis*.45).normalized(),up),position)
	sleep_camera.cull_mask=1048575 if p.dev_third_person else 1048571
	if p.dev_third_person:
		var focus=bed+Vector3.UP*.1; var wanted=bed+Vector3(1.7,1.2,1.2)
		var ray=PhysicsRayQueryParameters3D.create(focus,wanted,9); ray.exclude=[p.get_rid()]
		var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): wanted=hit.position+(focus-wanted).normalized()*.18
		target=Transform3D(Basis.looking_at((focus-wanted).normalized()),wanted)
	sleep_camera.global_transform=source_camera.interpolate_with(target,smoothstep(.2,2.4,t))
	sleep_camera.current=true
	if dream:
		dream.frame(t)
		return
	var black=smoothstep(2.5,3.6,t)*(1-smoothstep(6.1,7.2,t))
	sleep_fade.color=Color(.005,.008,.012,black)
	if bool(scene.nightmare) and t>3.8 and t<5.8:
		if not is_instance_valid(nightmare):
			var skin="cast/wrapper/MonsterPSX"
			var still: bool=scene.get("still_nightmare",false)
			var room: int=-1
			if still:
				room=int(c.Layout.assignment(c,p.peer_id).room)
				skin=c.public.five_day.world.actors.get("intruder_"+str(room),{}).get("skin","cast/psx/Character_29_Female")
			nightmare=load("res://scripts/staff_avatar.gd").new(); c.map.add_child(nightmare); nightmare.build(false,3,skin); nightmare.global_position=Vector3(bed.x,p.global_position.y,bed.z+1.4); nightmare.rotation.y=PI
			if still: prepare_bedside_bounce(room)
			else: nightmare.play_action("windup",2)
			c.game.sound.effect("attack_breath",-25)
		black=.36+.08*sin(t*13); sleep_fade.color.a=black
		sleep_camera.look_at(nightmare.global_position+Vector3.UP*1.3)
		if is_instance_valid(bedside_bounce):
			bedside_bounce.light_energy=.24*smoothstep(3.8,4.18,t)*(1.0-smoothstep(5.42,5.8,t))
	elif is_instance_valid(nightmare):
		nightmare.queue_free(); nightmare=null; bedside_bounce=null

func prepare_bedside_bounce(room: int):
	if c.map.get_meta("layout_revision","")!="huaiyin-v6" or room<0 or room>2: return
	# Spill from the boarded window onto the surrounding wall; the middle
	# room looks away from its window, so use the return next to its desk lamp.
	var fixtures=["Glass","Desk_lamp_004","Glass_008"]
	var returns=[Vector3(.30,.24,-.64),Vector3(-.12,.59,.10),Vector3(-.12,.20,-.64)]
	var anchor=c.map.get_node_or_null("Buildings/A02/"+fixtures[room]) as MeshInstance3D
	if not anchor or not anchor.mesh: return
	var bounds: AABB=anchor.global_transform*anchor.mesh.get_aabb()
	bedside_bounce=OmniLight3D.new()
	bedside_bounce.name="BedsideBounce"
	bedside_bounce.light_color=Color("93aaca") if room!=1 else Color("b4a28b")
	bedside_bounce.light_energy=0.0
	bedside_bounce.light_specular=0.0
	bedside_bounce.light_bake_mode=Light3D.BAKE_DISABLED
	# Only existing room surfaces receive this bounce, never the cast.
	bedside_bounce.light_cull_mask=c.home_lighting.LAYER
	bedside_bounce.omni_range=1.9
	bedside_bounce.omni_attenuation=1.45
	nightmare.add_child(bedside_bounce)
	bedside_bounce.global_position=bounds.get_center()+returns[room]

func finish_sleep():
	if not sleeping: return
	for id in saved_avatars:
		var p=c.game.players.get(id)
		if is_instance_valid(p):
			p.avatar.set_meta("sleep_pose",false)
			p.avatar.top_level=saved_avatars[id].top_level; p.avatar.transform=saved_avatars[id].transform; p.avatar.visible=saved_avatars[id].visible; p.avatar.locomotion="idle"
	for node in [sleep_camera,sleep_layer,nightmare]:
		if is_instance_valid(node): node.queue_free()
	dream=null
	sleep_camera=null; sleep_fade=null; sleep_layer=null; nightmare=null; bedside_bounce=null; saved_avatars.clear(); sleeping=false
	if is_instance_valid(c.ui): c.ui.visible=saved_ui_visible
	if is_instance_valid(c.game.local_player):
		var player=c.game.local_player
		player.camera.current=true; player.camera.transform=saved_camera
		if c.public.get("stage","")=="morning" and c.public.get("sleep_scene",{}).has("safe07_points"):
			var bed=int(c.safe07.live_row(player.peer_id).get("bed",-1))
			var door=c.targets.get(c.safe07.room_for(bed))
			if bed>=0 and is_instance_valid(door):
				var offset=door.global_position-player.global_position
				player.yaw=atan2(-offset.x,-offset.z); player.target_yaw=player.yaw; player.pitch=-.06
				player.camera.rotation=Vector3(player.pitch,player.yaw-player.rotation.y,0)
				c.game.sound.spatial("locker_rattle",door.global_position,-18)
				if is_instance_valid(c.safe07.fittings): c.safe07.fittings.wake(c.safe07.room_for(bed))
	c.game.ui_block=false
	c.game.pointer.resume_from_ui()
