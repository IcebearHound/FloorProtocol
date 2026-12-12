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
var sessions={}
var next_pulse=0.0
var saved_ui=true

func setup(world):
	_world=weakref(world); c=w.c
	var pane=c.map.get_node("Buildings/A02/Glass_006")
	var box=c.map.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
	# Three horizontal rows above the bottom; precisely between existing planks.
	aperture=Vector3(-8.75+Space.offset(c,"A02").x,box.position.y+.15+3*.32+.16,box.get_center().z-.09)
	view_origin=aperture+Vector3(0,0,-.10)
	# The original window's centre lies on the sofa footprint and projects
	# onto its raised surface. Stand on the surveyed floor lane beside it;
	# retain the actual timber aperture and optical observation guard.
	w.anchor("five_siege_window","客厅北窗 · 封板观察缝",aperture+Vector3(0,0,-.12),Space.point(c,"A02",Vector3(-9.8,.57,-17.8)))

func restore():
	close_peek(); sessions={}

func initialize(event: String):
	if event!="D5-01" or c.model.data.five_day.world.has("siege"): return
	c.model.data.five_day.world["siege"]={"deployed":false,"observed":{}}

func state() -> Dictionary: return c.model.data.five_day.world.get("siege",{})
func owns(key: String) -> bool: return key.begins_with("siege_")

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
			var ray=PhysicsRayQueryParameters3D.create(c.ORIGIN+Vector3(x,2,z),c.ORIGIN+Vector3(x,-1,z),1)
			var hit=space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y<.9 or hit.position.y-c.ORIGIN.y>.65: continue
			var at=hit.position-c.ORIGIN+Vector3.UP*.035
			if not supported(at) or c.residential_space.inside_home(c,c.ORIGIN+at): continue
			positions.append(at)
	if positions.size()<24: return # Keep pending if physics/map is not ready.
	for i in positions.size():
		var key="siege_"+str(i); w.spawn_actor(key,i%c.RESIDENT_SKINS.size(),positions[i],"siege_wait")
		var actor=c.model.data.five_day.world.actors[key]; actor["home"]=actor.position.duplicate(); actor.yaw=atan2(-8.75-positions[i].x,-16.76-positions[i].z)
	s.deployed=true; w.commit()

func move(body,state: Dictionary,delta: float):
	# The crowd stays outside in the morning. Exposed people can still attract
	# nearby individuals; walls and closed boards remain real protection.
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
	return Transform3D(Basis.looking_at(Vector3(0,0,1)),c.ORIGIN+view_origin)

func visible_count() -> int:
	if not c.game.clear_line(c.ORIGIN+view_origin,c.ORIGIN+aperture+Vector3(0,0,.04)): return 0
	var count=0; var eye=c.ORIGIN+aperture+Vector3(0,0,.15)
	# The glass is transparent. Rays start just outside its outer face; the
	# observer is fixed at the real timber gap, never at an arbitrary free camera.
	for key in w.actors:
		if not owns(key): continue
		var actor=w.actors[key]; var to=actor.global_position+Vector3.UP*1.4-eye
		if to.z>0 and absf(to.x)<to.z*1.5 and c.game.clear_line(eye,actor.global_position+Vector3.UP*1.4): count+=1
	return count

func request(id: int,action: String):
	if action=="stop": sessions.erase(id); return
	if state().is_empty() or not state().deployed: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))>2: return
	if action=="pulse": sessions[id]={"token":c.member_tokens.get(id,""),"at":float(c.model.data.total_time)}

func guard(id: int) -> String:
	if state().is_empty() or not state().deployed: return "街面情况尚未看清。"
	if float(state().observed.get(c.member_tokens.get(id,""),0))<2: return "按 F 从封板观察缝看清屋外情况。"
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
		var p=c.game.players[id]; var session=sessions.get(id,{})
		var observing=not session.is_empty() and session.token==c.member_tokens.get(id,"!") and float(c.model.data.total_time)-float(session.at)<.65 and p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))<2
		observing=observing or (not film.is_empty() and float(film.elapsed)>=w.tv.LEAD+w.tv.DURATION+3 and w.tv.cinematic_viewer(int(id)))
		if observing and not p.downed and not p.hidden and not p.traversing:
			var token=c.member_tokens.get(id,"")
			if not str(token).is_empty() and float(s.observed.get(token,0))<2: observers.append(token)
	if observers.is_empty() or visible_count()<3: return
	for token in observers: s.observed[token]=minf(2,float(s.observed.get(token,0))+delta)

func open_peek():
	if is_instance_valid(peek): return
	w.tv.cinema.finish(); c.close_panel(); saved_ui=c.ui.visible; c.ui.hide(); c.game.ui_block=true; c.game.pointer.suspend()
	peek=Camera3D.new(); peek.near=.008; peek.fov=74; peek.cull_mask=1048571; peek.environment=c.environment; w.root.add_child(peek); peek.global_transform=view_pose(); peek.current=true
	layer=CanvasLayer.new(); layer.layer=121; w.root.add_child(layer)
	var caption=c.label("封板观察缝 · Esc 返回",22); caption.position=Vector2(36,26); caption.size=Vector2(1180,50); layer.add_child(caption)
	c.request("five_siege","pulse",""); next_pulse=0

func close_peek():
	if not is_instance_valid(peek): return
	peek.queue_free(); peek=null
	if is_instance_valid(layer): layer.queue_free()
	layer=null
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	c.ui.visible=saved_ui; c.game.ui_block=c.paused or c.failure or c.panel.visible
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	c.request("five_siege","stop","")

func input(event: InputEvent) -> bool:
	if not is_instance_valid(peek): return false
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode) in [KEY_C,KEY_ESCAPE]: close_peek(); return true
	return not event.is_action_pressed("fullscreen")

func visuals():
	for key in w.actors:
		if not owns(key): continue
		var actor=w.actors[key]
		if not actor.avatar.has_node("AuthoredSilentMouth"):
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
	if not is_instance_valid(peek): return
	var p=c.game.local_player
	if c.paused or c.failure or p.downed or p.global_position.distance_to(c.ORIGIN+Space.point(c,"A02",Vector3(-8.75,.57,-17.6)))>2: close_peek(); return
	if float(c.public.total_time)>=next_pulse: next_pulse=float(c.public.total_time)+.2; c.request("five_siege","pulse","")

static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("deployed") is bool or not value.get("observed") is Dictionary or value.observed.size()>128: return false
	for token in value.observed:
		if not token is String or token.is_empty() or token.length()>64: return false
		var n=value.observed[token]
		if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>2: return false
	return true
