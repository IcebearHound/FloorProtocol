extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Bodies occupy independently checked street positions; observation is optical.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var aperture=Vector3.ZERO
var view_origin=Vector3.ZERO
var peek: Camera3D
var layer: CanvasLayer
var finder
const Callers=preload("res://scripts/campaign/near_callers.gd")
const Finder=preload("res://scripts/campaign/broadcast_viewfinder.gd")
const Sound=preload("res://scripts/world_interaction_audio.gd")
const REPLIES=[.16,.78,1.68]
var last_time=-INF
const Answer=preload("res://scripts/campaign/porch_answer.gd")
var footing=preload("res://scripts/campaign/street_footing.gd").new()
var neighbours=preload("res://scripts/campaign/street_hesitation.gd").new()
var sessions={}
var next_pulse=0.0
var saved_ui=true

func setup(world):
	_world=weakref(world); c=w.c
	# Use the opening cut by the actual installed screen, not a second grid.
	aperture=w.preparation.boarding.boards.north.sight
	view_origin=aperture+Vector3(0,0,-.092)
	# The original window's centre lies on the sofa footprint and projects
	# onto its raised surface. Stand on the surveyed floor lane beside it;
	# retain the actual timber aperture and optical observation guard.
	w.anchor("five_siege_window","客厅北窗 · 封板观察缝",aperture+Vector3(0,0,-.12),Space.point(c,"A02",Vector3(-9.8,.57,-17.8)))

func available() -> bool:
	return c.public.five_day.world.get("siege",{}).get("deployed",false)

func restore():
	footing.clear()
	neighbours.clear()
	close_peek(); sessions={}; last_time=-INF

func initialize(event: String):
	if event!="D5-01" or c.model.data.five_day.world.has("siege"): return
	c.model.data.five_day.world["siege"]={"deployed":false,"observed":{}}

func state() -> Dictionary: return c.model.data.five_day.world.get("siege",{})
func owns(key: String) -> bool: return key.begins_with("siege_")

# An opened entrance can be heard from the first ranks, even though the
# resident behind it is still inside the house bounds. Sample the approach
# once on a successful handle action, not once per actor per physics tick.
func responders(door: String) -> Array:
	if door not in w.refuge.DOORS.values() or not state().get("deployed",false): return []
	var world=c.model.data.five_day.world
	if world.get("well_aid",{}).get("alarm_on",false): return []
	var side=w.refuge.DOORS.find_key(door)
	var outside: Vector3=w.refuge.OUTSIDE[side]
	var eye=c.ORIGIN+Vector3.UP*1.25
	var distances={}
	for key in world.actors:
		if not owns(key) or (w.refuge.active() and key in w.refuge.ACTORS): continue
		var row=world.actors[key]
		if row.phase!="siege_wait" or row.chasing or row.has("door_hunt") or row.has("hunt_post"): continue
		var at=Vector3(row.position[0],row.position[1],row.position[2])
		var gap=at-outside
		if gap.z< -1. or absf(gap.x)>3.5 or absf(gap.y)>1. or gap.length_squared()>8.*8.: continue
		if c.game.clear_line(eye+at,eye+outside): distances[key]=gap.length_squared()
	var keys=distances.keys()
	keys.sort_custom(func(a,b): return distances[a]<distances[b])
	return keys.slice(0,3)

func supported(at: Vector3) -> bool:
	var space=c.map.get_world_3d().direct_space_state
	var shape=CapsuleShape3D.new(); shape.radius=.29; shape.height=1.74
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=9; query.transform.origin=c.ORIGIN+at+Vector3.UP*.9
	return space.intersect_shape(query,1).is_empty()

func deploy():
	var s=state(); var positions=[]
	var space=c.map.get_world_3d().direct_space_state
	for z in [-13.0,-10.5,-8.0,-5.5,-3.0]:
		for x in [-12.0,-9.6,-7.2,-4.8,-2.4,0.0,-14.4,-16.8,-19.2]:
			if positions.size()>=32: break
			# A bounded offset keeps each neighbour over a metre apart. If
			# it hits a kerb, shrub or wall, retry the surveyed position.
			var shift=Vector2(.47*sin(x+z*3.4),.48*cos(4*x+z))
			for d in [shift,Vector2.ZERO]:
				var top=c.ORIGIN+Vector3(x+d.x,2,z+d.y)
				var ray=PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*3,1)
				var hit=space.intersect_ray(ray)
				if hit.is_empty() or hit.normal.y<.9 or hit.position.y-c.ORIGIN.y>.65: continue
				var at=hit.position-c.ORIGIN+Vector3.UP*.035
				if not supported(at) or c.residential_space.inside_home(c,c.ORIGIN+at): continue
				positions.append(at)
				break
	if positions.size()<24: return # Keep pending if physics/map is not ready.
	for i in positions.size():
		var key="siege_"+str(i); w.spawn_actor(key,i%c.RESIDENT_SKINS.size(),positions[i],"siege_wait")
		var actor=c.model.data.five_day.world.actors[key]; actor["home"]=actor.position.duplicate(); actor.yaw=atan2(aperture.x-positions[i].x,aperture.z-positions[i].z)
	s.deployed=true; w.commit()

func move(body,state: Dictionary,delta: float):
	# Unassigned neighbours still react to exposed people on the street.
	# Door responders already took the host's normal pursuit path.
	var target=null
	for p in c.game.players.values():
		if p.downed or p.hidden or p.traversing: continue
		# Distant people cannot be acquired. Keep current home/visibility checks
		# for every in-range candidate, without retaining targets across ticks.
		if body.global_position.distance_to(p.global_position)<4 and not c.residential_space.inside_home(c,p.global_position) and c.game.clear_line(body.global_position+Vector3.UP*1.2,p.global_position+Vector3.UP*1.2): target=p; break
	if target!=null:
		body.travel_speed=2.7; body.move_direct(target.global_position,delta)
		body.pursuit.present_target(c,body,target,1.4)
	else:
		var origin=Vector3(state.home[0],state.home[1],state.home[2])+c.ORIGIN
		# Refuge pressure can leave this body indoors, away from its exterior home.
		if body.global_position.distance_to(origin)>.12: body.travel_speed=1; body.travel(c,origin,delta)
		else: body.velocity=Vector3.ZERO; body.moving=false

func view_pose() -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(-.29,-.056,1).normalized()),c.ORIGIN+view_origin)

func visible_count() -> int:
	if not c.game.clear_line(c.ORIGIN+view_origin,c.ORIGIN+aperture+Vector3(0,0,.04)): return 0
	var count=0
	var origin=c.ORIGIN+view_origin
	var lens=view_pose().affine_inverse()
	# The glass is transparent. Rays start just outside its outer face; the
	# observer is fixed at the real timber gap, never at an arbitrary free camera.
	for key in w.actors:
		if not owns(key): continue
		if not w.actors[key].visible: continue
		var at=w.actors[key].global_position+Vector3.UP*1.4
		var point=lens*at
		# Stay within even the tighter focus crop, and check the actual
		# bearing through the slat before testing beyond the glazing.
		if point.z>=0 or absf(point.x)>-.46*point.z or absf(point.y)>-.29*point.z: continue
		var ray=at-origin
		var slope=ray/ray.z
		var depth=aperture.z-view_origin.z
		if not c.game.clear_line(origin,origin+slope*(depth+.04)): continue
		if c.game.clear_line(origin+slope*(depth+.15),at): count+=1
	return count

func request(id: int,action: String):
	if action=="stop": sessions.erase(id); return
	if state().is_empty() or not state().deployed: return
	if action.begins_with("portrait/"):
		Callers.record(self,id,action.trim_prefix("portrait/"))
		return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))>2: return
	if action=="pulse": sessions[id]={"token":c.member_tokens.get(id,""),"at":float(c.model.data.total_time)}

func at_port(id: int,p) -> bool:
	var s=sessions.get(id,{})
	if s.is_empty() or s.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(s.at)>=.65: return false
	return p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))<2.

func guard(id: int) -> String:
	if state().is_empty() or not state().deployed: return "街面情况尚未看清。"
	if float(state().observed.get(c.member_tokens.get(id,""),0))<2: return "按 Q 从封板观察缝看清屋外情况。"
	return ""

func tick(delta: float):
	var s=state()
	if s.is_empty(): return
	if not s.deployed: deploy(); return
	# Visibility matters only while a real, eligible observer still needs time.
	# The physical crowd and its threat movement continue independently.
	var observers=[]
	var film=w.tv.state()
	for id in c.game.players:
		var p=c.game.players[id]
		var observing=at_port(int(id),p)
		observing=observing or (not film.is_empty() and w.tv.observing_street(int(id)))
		if observing and not p.downed and not p.hidden and not p.traversing:
			var token=c.member_tokens.get(id,"")
			if not str(token).is_empty() and float(s.observed.get(token,0))<2: observers.append(token)
	if observers.is_empty() or visible_count()<3: return
	for token in observers: s.observed[token]=minf(2,float(s.observed.get(token,0))+delta)

func open_peek():
	if is_instance_valid(peek): return
	w.tv.cinema.finish(); c.close_panel(); saved_ui=c.ui.visible; c.ui.hide(); c.game.ui_block=true; c.game.pointer.suspend()
	peek=Camera3D.new(); peek.near=.008; peek.fov=58; peek.cull_mask=1048571; peek.environment=c.environment; w.root.add_child(peek); peek.global_transform=view_pose(); peek.current=true
	layer=CanvasLayer.new(); layer.layer=121; w.root.add_child(layer)
	finder=Finder.new(); finder.install(layer,close_peek,focus)
	c.request("five_siege","pulse",""); next_pulse=0

func close_peek():
	if not is_instance_valid(peek): return
	footing.clear()
	neighbours.clear()
	peek.queue_free(); peek=null
	if is_instance_valid(layer): layer.queue_free()
	layer=null; finder=null
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	c.ui.visible=saved_ui; c.game.ui_block=c.paused or c.failure or c.panel.visible
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	c.request("five_siege","stop","")

func input(event: InputEvent) -> bool:
	if not is_instance_valid(peek): return false
	if finder.scan_input(event): return true
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code in [KEY_C,KEY_ESCAPE]: close_peek(); return true
		if code==KEY_Q: focus(); return true
	return not (event is InputEventMouse or event.is_action_pressed("fullscreen"))

func focus():
	if not is_instance_valid(peek): return
	finder.apply_lens(true,not finder.focused)
	peek.fov=35 if finder.focused else 58

func knock_time() -> float:
	return float(w.tv.Film.shots(c.public.five_day.codes)[2].start)

func tap_strength(time: float) -> float:
	var age=time-knock_time()
	for beat in REPLIES:
		if age>=beat and age<beat+.52: return 1.-smoothstep(beat,beat+.52,age)
	return 0.

# Three answers to "有人敲门". Camera changes and loading a later
# checkpoint must not retrigger sound. Clients share the programme clock.
func street_turn() -> float:
	var f=c.public.five_day
	if f.event!="D5-01" or not f.world.has("broadcast"): return INF
	var age=float(f.world.broadcast.elapsed)-w.tv.LEAD-knock_time()
	if age>last_time and age-last_time<.5:
		for beat in REPLIES:
			if last_time<beat and beat<=age: Sound.play(c,w.preparation.boarding.boards.north,"slat_reply")
	last_time=age
	return age

func visuals():
	var target=c.targets.get("five_siege_window")
	var mask=4 if available() else 0
	if is_instance_valid(target) and target.collision_layer!=mask: target.collision_layer=mask
	var age=street_turn()
	var on_air=c.public.five_day.event=="D5-01" and is_finite(age)
	var watching=footing.watching(c,peek,w.tv.cinema)
	var residents=c.public.five_day.world.actors if watching else null
	for key in w.actors:
		if not owns(key): continue
		var actor=w.actors[key]
		if watching: footing.seat(c,actor,residents.get(key))
		if actor.avatar.appearance==c.RESIDENT_SKINS[0]:
			var echo=actor.avatar.skeleton.get_node_or_null("Answer101")
			if not echo and on_air:
				echo=Answer.new()
				echo.listen(actor.avatar,int(int(key.trim_prefix("siege_"))/c.RESIDENT_SKINS.size())%3)
			if echo and (on_air or echo.show_key):
				echo.answer(age-REPLIES[echo.chorus]-.18,on_air and not actor.moving)
		# The street turns in three waves. Only turn the visible rig, never
		# the host's collision body, pursuit heading or saved home position.
		if age<3. or actor.has_meta("turning"):
			var index=int(key.trim_prefix("siege_"))
			var beat=REPLIES[index%3]+.035*(index%7)
			var away=0. if actor.moving or age>=3. else 1.-smoothstep(beat,beat+.56,age)
			actor.avatar.rotation.y=away*(1.29+.42*sin(index*3.7))*(1. if index%2 else -1.)
			if age<3.: actor.set_meta("turning",true)
			else: actor.remove_meta("turning")
		if not actor.avatar.has_node("AuthoredSilentMouth"):
			preload("res://scripts/campaign/visiting_clothes.gd").imitation(actor.avatar)
			var face=w.Assets.instantiate("siege_mouth_animation"); face.name="AuthoredSilentMouth"; actor.avatar.add_child(face); face.bind(actor.avatar)
	# Reuse the existing rig's idle head rotation for the nearest listener.
	var listener=w.actors.get("siege_1")
	if is_instance_valid(listener) and not listener.has_meta("listening_pose"):
		# Listening is a character-specific pose; leave shared locomotion intact.
		var animation=listener.avatar.animation.get_animation("motion/idle").duplicate(true)
		var library=listener.avatar.animation.get_animation_library("motion").duplicate()
		listener.avatar.animation.remove_animation_library("motion"); listener.avatar.animation.add_animation_library("motion",library)
		library.remove_animation("idle"); library.add_animation("idle",animation)
		var changed=false
		for track in animation.get_track_count():
			var path=animation.track_get_path(track)
			if animation.track_get_type(track)!=Animation.TYPE_ROTATION_3D or path.get_subname_count()==0 or listener.avatar.Motion.tag(str(path.get_subname(0)))!="head": continue
			for key in animation.track_get_key_count(track):
				var value=animation.track_get_key_value(track,key)
				animation.track_set_key_value(track,key,value*Quaternion(Vector3.BACK,.22))
			changed=true
		listener.set_meta("listening_pose",changed)
	if watching or neighbours.lens: neighbours.frame(footing,w.actors,residents,age,view_origin)
	if watching:
		var scope=w.tv.cinema.finder if w.tv.cinema.active else finder
		if scope is Finder and scope.focused: scope.study(self,footing.camera)
	if not is_instance_valid(peek): return
	var p=c.game.local_player
	if c.paused or c.failure or p.downed or p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))>2: close_peek(); return
	if float(c.public.total_time)>=next_pulse: next_pulse=float(c.public.total_time)+.2; c.request("five_siege","pulse","")

func browsing_faces() -> bool:
	if not w: return false
	var scope=w.tv.cinema.finder if w.tv.cinema.active else finder
	return scope is Finder and is_instance_valid(scope.closeups) and scope.closeups.is_visible_in_tree()

static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("deployed") is bool or not value.get("observed") is Dictionary or value.observed.size()>128: return false
	for token in value.observed:
		if not token is String or token.is_empty() or token.length()>64: return false
		var n=value.observed[token]
		if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>2: return false
	return Callers.valid(value)
