extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Bank=preload("res://scripts/campaign/lens_bank.gd")
## Local optical frames are deliberately delayed; they are never a safety certificate.
const DELAY=2.0
const INTERVAL=.5
var MOUNT:
	get: return Space.point(c,"A02",Vector3(-19.35,2.75,-26.74))
var SUBJECT:
	get: return Space.point(c,"A02",Vector3(-20.4,.9,-26.65))
const PANEL="five_well_watch"
const TARGET="five_well_screen"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var camera_model: Node3D
var viewport: SubViewport
var camera: Camera3D
var feed: TextureRect
var marker: Bank.VisitorBox
var face: Control
var seen=false
var checked=false
var frames=[]
var pending=false
var epoch=0
var next_sample=0.0
var displayed_at=-1.0
var opener_token=""

func setup(world):
	_world=weakref(world); c=w.c
	camera_model=preload("res://scripts/campaign/camera_mount.gd").build(w.root,MOUNT,c.ORIGIN+SUBJECT,Vector3.LEFT)
	camera_model.name="ServiceWellOptics"
	var bench=w.underground.repair.BENCH
	w.anchor(TARGET,"检修台 · 井口延时影像",bench+Vector3(-.47,1.06,-.30),bench+Vector3(-.47,.04,-1.05))
	c.targets[TARGET].get_child(0).shape.size=Vector3(.50,.28,.065)

func eye() -> Vector3:
	return preload("res://scripts/campaign/camera_mount.gd").lens_position(camera_model)

func permitted(view: Dictionary,p) -> bool:
	if view.five_day.event!="D5-03" or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return false
	return c.Reach.accessible(p,c.targets[TARGET],2.4) or c.Reach.accessible(p,c.targets.five_bypass_indicator,2.4)

func online() -> bool:
	return c.public.five_day.world.get("underground",{}).get("metro_power",false)

func local_token() -> String:
	return c.member_tokens.get(c.game.local_player.peer_id,c.game.reconnect_token.sha256_text())

func open():
	if not permitted(c.public,c.game.local_player): return
	c.open_panel(PANEL)

func panel(key: String) -> bool:
	if key!=PANEL: return false
	clear()
	opener_token=local_token()
	face=preload("res://scripts/campaign/well_console.gd").new()
	c.panel_body.add_child(face)
	face.mount(c)
	feed=face.feed
	marker=Bank.VisitorBox.new()
	feed.add_child(marker); marker.hide()
	# Recognizing a person in a delayed image is not a safety check.
	marker.pressed.connect(marker.acknowledge)
	face.update_state(c.public.five_day,online(),-1.,false,0.)
	viewport=SubViewport.new(); viewport.size=Vector2i(640,360); viewport.world_3d=c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; w.root.add_child(viewport)
	camera=Camera3D.new(); camera.name="OpticalCamera"; viewport.add_child(camera); camera.global_position=eye(); camera.look_at(c.ORIGIN+SUBJECT); camera.fov=78; camera.near=.035; camera.cull_mask=1048571; camera.environment=c.environment; camera.current=true
	next_sample=0; return true

func clear():
	epoch+=1; pending=false; frames=[]; displayed_at=-1; opener_token=""
	if is_instance_valid(viewport): viewport.queue_free()
	viewport=null; camera=null; feed=null; marker=null; face=null; seen=false

func sample():
	if pending or not is_instance_valid(viewport) or DisplayServer.get_name()=="headless": return
	pending=true; var version=epoch; var source=viewport
	# Keep the observation and its optical sample inseparable. Never use
	# current motion to caption a two-second-old frame.
	var observed=c.public.five_day.world.well_repair.surface_people>0
	var bounds=Evidence.visitor_box(source,w.actors.get(w.underground.aid.ACTOR))
	source.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if epoch!=version or not is_instance_valid(source): return
	var picture=source.get_texture().get_image()
	if online() and not picture.is_empty(): frames.append({"seen":observed,"bounds":bounds,"time":float(c.public.total_time),"texture":ImageTexture.create_from_image(picture)})
	pending=false

func visuals():
	c.targets[TARGET].collision_layer=4 if c.public.five_day.event=="D5-03" else 0
	if c.public.five_day.event!="D5-03" or not c.public.five_day.done.has("rubbing"): checked=false
	if not is_instance_valid(viewport): return
	var p=c.game.local_player
	if c.modal_key!=PANEL or not c.panel.visible: clear(); return
	if c.paused or c.failure or not permitted(c.public,p) or opener_token!=local_token():
		c.close_panel(); clear(); return
	var f=c.public.five_day
	if not online():
		if pending: epoch+=1; pending=false
		frames.clear(); feed.texture=null; marker.hide(); displayed_at=-1.; seen=false; next_sample=0.
		face.update_state(f,false,-1.,false,0.)
		return
	var now=float(c.public.total_time)
	if now>=next_sample: next_sample=now+INTERVAL; sample()
	while not frames.is_empty() and now-float(frames[0].time)>=DELAY:
		var frame=frames.pop_front()
		feed.texture=frame.texture; displayed_at=frame.time; seen=frame.seen
		if frame.bounds.has_area(): marker.track("well",w.underground.aid.ACTOR,frame.bounds,false,null,false)
		else: marker.hide()
	var delay=now-displayed_at if displayed_at>=0 else -1.
	if delay>DELAY+1.5:
		feed.texture=null; marker.hide(); seen=false
	elif delay>=DELAY and feed.texture!=null and f.done.has("rubbing") and int(f.world.well_lift.owner)==p.peer_id:
		checked=true
	var warmup=clampf((now-float(frames[0].time))/DELAY,0.,1.) if not frames.is_empty() else 0.
	face.update_state(f,true,delay,seen,warmup)

func restore(): clear(); camera_model=null; checked=false
