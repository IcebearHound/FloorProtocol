extends RefCounted
## Local, optional narrative viewpoint. Never moves a character or a shared clock.
const PREFS="user://five-day-camera.cfg"
var _tv: WeakRef
var tv:
	get: return _tv.get_ref() if _tv else null
var c
var camera: Camera3D
var layer: CanvasLayer
var subtitle: Label
var subtitle_backing: ColorRect
const Finder=preload("res://scripts/campaign/broadcast_viewfinder.gd")
var finder
var at_window=false
var focused=false
var active=false
var attempted=false
var reduced=false
var saved_ui=true
var heartbeat=-1.0
var start_position=Vector3.ZERO

func setup(value):
	_tv=weakref(value); c=tv.c; attempted=false
	var prefs=ConfigFile.new()
	if prefs.load(PREFS)==OK: reduced=bool(prefs.get_value("camera","reduced_tv_motion",false))

func input(event: InputEvent) -> bool:
	if not active: return false
	if finder.scan_input(event): return true
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_F: toggle_window(); return true
		if code==KEY_Q: focus(); return true
		if code==KEY_V and tv.live() and tv.Media.matches(c.public.five_day.codes):
			tv.read_headlines(); return true
		if code==KEY_R and not c.public.five_day.world.broadcast.finished:
			tv.read_instead(); return true
		if code in [KEY_C,KEY_ESCAPE]: finish(); return true
	return not (event is InputEventMouse or event.is_action_pressed("fullscreen"))

func options(parent: Control) -> CheckBox:
	var option=CheckBox.new(); option.text="固定机位"; option.tooltip_text="减弱电视运镜，改用固定机位切换"; option.button_pressed=reduced; parent.add_child(option)
	option.toggled.connect(func(value):
		reduced=value; var prefs=ConfigFile.new(); prefs.load(PREFS); prefs.set_value("camera","reduced_tv_motion",value); prefs.save(PREFS))
	return option

func start():
	if active: return
	# The loading sequence first creates a temporary spawn, then restores the
	# saved member pose. Anchor the narrative view only after both are ready.
	if is_instance_valid(c.game.campaign_loading) and c.game.campaign_loading.busy: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if not c.residential_space.inside_home(c,p.global_position): return
	attempted=true
	c.close_panel(); c.actions.finish(); saved_ui=c.ui.visible; c.ui.hide()
	c.game.ui_block=true; c.game.pointer.suspend(); active=true; start_position=p.global_position
	camera=Camera3D.new(); camera.name="BroadcastNarrativeView"; camera.near=.008; camera.fov=42; camera.far=200; camera.cull_mask=1048571; camera.environment=c.environment; tv.w.root.add_child(camera); camera.current=true
	layer=CanvasLayer.new(); layer.layer=121; tv.w.root.add_child(layer)
	finder=Finder.new()
	finder.install(layer,finish,focus)
	finder.link_live(tv,toggle_window,tv.read_instead)
	subtitle=finder.subtitle
	subtitle_backing=finder.subtitle_backing
	at_window=false; focused=false
	finder.apply_lens(false,false)
	c.request("five_broadcast","cinema",""); heartbeat=float(c.public.total_time)+.2

func finish():
	if not active: return
	active=false
	if is_instance_valid(camera): camera.queue_free()
	if is_instance_valid(layer): layer.queue_free()
	camera=null; layer=null; subtitle=null; subtitle_backing=null; finder=null; at_window=false; focused=false
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	c.ui.visible=saved_ui
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	c.request("five_broadcast","cinema_stop","")

func pose(at: Vector3,focus: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at((focus-at).normalized()),at)

func screen_pose(name: String,offset: float=1.21) -> Transform3D:
	for screen in tv.screens:
		if screen.name==name:
			var at=screen.node.to_global(screen.point)
			return pose(at+screen.front*offset,at)
	return Transform3D.IDENTITY

func can_look(time: float) -> bool:
	return time>=0 and time<tv.duration() and tv.w.siege.available()

func pulse():
	heartbeat=float(c.public.total_time)+.2
	c.request("five_broadcast","cinema_pulse","window" if at_window else "")

func toggle_window():
	if not active: return
	var elapsed=float(c.public.five_day.world.broadcast.elapsed)
	if not can_look(elapsed-tv.LEAD): return
	at_window=not at_window
	focused=false
	frame(elapsed)
	pulse()

func focus():
	if not active or not finder.street: return
	focused=not focused
	frame(float(c.public.five_day.world.broadcast.elapsed))

func frame(elapsed: float):
	var time=elapsed-tv.LEAD
	var end=tv.duration()
	var outside=at_window or time>=end+3.
	if outside!=finder.street or focused!=finder.focused: finder.apply_lens(outside,focused)
	# Match-cut between real sets. Never interpolate through a floor or wall.
	var transform
	camera.fov=42
	if outside:
		transform=tv.w.siege.view_pose()
		camera.fov=35 if focused else 58
	elif elapsed<2:
		var names=["TV_03_001","TV_FiveDaySouth","TV_04"]
		var room=int(c.Layout.assignment(c,c.game.multiplayer.get_unique_id()).room)
		transform=screen_pose(names[room])
	else:
		var pull=0. if reduced else .21*(1.-smoothstep(2,tv.LEAD,elapsed)+smoothstep(end,end+2.6,time))
		transform=screen_pose("TV_03",1.21+pull)
	camera.global_transform=transform; camera.current=true
	var shot={}
	var words=""
	var codes=c.public.five_day.codes
	if time>=0 and time<end:
		shot=tv.Film.frame(time,codes)
		words=tv.Media.caption(time) if tv.Media.matches(codes) else legacy_phrase(shot)
	finder.programme(maxi(0,ceili(end-time)),shot,tv.Film.shots(codes).size(),words,can_look(time),tv.w.siege.tap_strength(time))

# Older recordings have different speech, timing and session codes. Keep
# whole phrases from their own transcript rather than applying v19's edit.
static func legacy_phrase(shot: Dictionary) -> String:
	var line=str(shot.subtitle)
	var at=int(line.length()*shot.progress)
	var start=0
	for i in line.length():
		if line[i] in "。！？；" or (i-start>=17 and line[i]=="，"):
			if i>=at: return line.substr(start,i-start+1)
			start=i+1
	return line.substr(start)

func visuals():
	var s=c.public.five_day.world.get("broadcast",{})
	var eligible=c.public.five_day.event=="D5-01" and not s.is_empty() and float(s.elapsed)<tv.LEAD+tv.duration()+tv.TAIL
	if not eligible or c.failure or c.paused: finish(); return
	if not attempted and not c.life_view.sleeping: start()
	if not active: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.global_position.distance_to(start_position)>.8: finish(); return
	c.ui.hide(); c.game.ui_block=true
	if float(c.public.total_time)>=heartbeat: pulse()
	frame(float(s.elapsed))
