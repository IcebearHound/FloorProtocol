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
const Feeds=preload("res://scripts/campaign/broadcast_feeds.gd")
var finder
var skip_hold
var feeds
var source=""
var channel=Feeds.MAIN
# A manual cut gets ten uninterrupted seconds. Inspection holds its lens
# until the viewer pulls back. Neither one changes the shared programme.
var manual_until=0.
var at_window: bool:
	get: return channel==Feeds.NORTH
var mobile: bool:
	get: return active and source=="phone"
var focused=false
var active=false
var attempted=false
var rejoin=false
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
	if skip_hold.handle(event): return true
	if finder.scan_input(event): return true
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		step_channel(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1); return true
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code>=KEY_1 and code<KEY_1+Feeds.NAMES.size(): select_channel(code-KEY_1); return true
		if code in [KEY_LEFT,KEY_RIGHT]: step_channel(-1 if code==KEY_LEFT else 1); return true
		if code==KEY_F: toggle_window(); return true
		if code==KEY_Q: focus(); return true
		if code==KEY_V and tv.live() and tv.Media.matches(c.public.five_day.codes):
			tv.read_headlines(); return true
		if code==KEY_R and not c.public.five_day.world.broadcast.finished:
			tv.read_instead(); return true
		if code in [KEY_C,KEY_ESCAPE]: skip_hold.hint(); return true
	return not (event is InputEventMouse or event.is_action_pressed("fullscreen"))

func options(parent: Control) -> CheckBox:
	var option=CheckBox.new(); option.text="固定机位"; option.tooltip_text="减弱电视运镜，改用固定机位切换"; option.button_pressed=reduced; parent.add_child(option)
	option.toggled.connect(func(value):
		reduced=value; var prefs=ConfigFile.new(); prefs.load(PREFS); prefs.set_value("camera","reduced_tv_motion",value); prefs.save(PREFS))
	return option

func start(station: String=""):
	if active: return
	# The loading sequence first creates a temporary spawn, then restores the
	# saved member pose. Anchor the narrative view only after both are ready.
	if is_instance_valid(c.game.campaign_loading) and c.game.campaign_loading.busy: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if station=="phone":
		if not tv.live() or not tv.can_receive(): return
	elif not c.residential_space.inside_home(c,p.global_position): return
	attempted=true
	source=station
	manual_until=0. if station.is_empty() else float(c.public.five_day.world.broadcast.elapsed)-tv.LEAD+1.5*tv.rate()
	channel=Feeds.MAIN; focused=false
	c.close_panel(); c.actions.finish(); saved_ui=c.ui.visible; c.ui.hide()
	c.game.ui_block=true; c.game.pointer.suspend(); active=true; start_position=p.global_position
	camera=Camera3D.new(); camera.name="BroadcastNarrativeView"; camera.near=.008; camera.fov=42; camera.far=200; camera.cull_mask=1048571; camera.environment=c.environment; tv.w.root.add_child(camera); camera.current=true
	layer=CanvasLayer.new(); layer.layer=121; tv.w.root.add_child(layer)
	finder=Finder.new()
	finder.install(layer,Callable(),focus)
	finder.link_live(tv,toggle_window,tv.read_instead,select_channel)
	# Only leave this viewer. The emergency broadcast continues on the set.
	skip_hold=preload("res://scripts/media_skip.gd").mount(finder,c.game,finish,Callable(),Vector2(32,113))
	skip_hold.hint()
	subtitle=finder.subtitle
	subtitle_backing=finder.subtitle_backing
	finder.apply_lens(false,false)
	c.request("five_broadcast","cinema","phone" if mobile else ""); heartbeat=float(c.public.total_time)+.2
	frame(float(c.public.five_day.world.broadcast.elapsed))

func finish():
	if not active: return
	active=false; rejoin=false
	skip_hold=null
	# A tuner can start its own audio in the same input callback.
	if is_instance_valid(tv.w.media.receiver): tv.w.media.receiver.stop()
	if is_instance_valid(feeds):
		feeds.suspend()
		feeds.queue_free()
	feeds=null
	if is_instance_valid(camera): camera.queue_free()
	if is_instance_valid(layer): layer.hide(); layer.queue_free()
	camera=null; layer=null; subtitle=null; subtitle_backing=null; finder=null
	channel=Feeds.MAIN; source=""; focused=false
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
	select_channel(Feeds.MAIN if at_window else Feeds.NORTH)

func step_channel(direction: int):
	var next=posmod(channel+direction,Feeds.NAMES.size())
	if next==Feeds.NORTH and not can_look(float(c.public.five_day.world.broadcast.elapsed)-tv.LEAD):
		next+=direction
	select_channel(next)

func select_channel(index: int):
	if not active or not tv.live() or index<0 or index>=Feeds.NAMES.size(): return
	var elapsed=float(c.public.five_day.world.broadcast.elapsed)
	if index==Feeds.NORTH and not can_look(elapsed-tv.LEAD): return
	skip_hold.reset()
	manual_until=elapsed-tv.LEAD+10.*tv.rate()
	channel=index; focused=false
	heartbeat=-1.
	frame(elapsed)

func focus():
	if not active or not (finder.street or finder.remote): return
	focused=not focused
	var elapsed=float(c.public.five_day.world.broadcast.elapsed)
	manual_until=elapsed-tv.LEAD+10.*tv.rate()
	frame(elapsed)

func receiver_pose() -> Transform3D:
	if mobile: return c.game.local_player.camera.global_transform
	return screen_pose(tv.SETS.get(source,tv.SETS.television))

func frame(elapsed: float):
	if not active: return
	var time=maxf(0.,elapsed-tv.LEAD)
	var end=tv.duration()
	var previous=channel
	var automatic=not reduced and not focused and time>=manual_until
	if automatic and time<end:
		channel=Feeds.directed_channel(time,can_look(time))
	if time>=end and channel>=Feeds.PORCH:
		channel=Feeds.MAIN; focused=false
	var outside=at_window or time>=end+3.
	var remote=channel>=Feeds.PORCH
	if outside!=finder.street or remote!=finder.remote or focused!=finder.focused: finder.apply_lens(outside,focused,remote)
	# Hard cuts: don't fly through a floor or carry a portrait's close-up
	# transform into an unrelated camera. All full-screen sets use the clean feed.
	if remote:
		if not feeds:
			feeds=Feeds.new()
			tv.w.root.add_child(feeds)
		feeds.present(tv.w,camera,channel,time,focused)
	else:
		if feeds: feeds.suspend()
		camera.cull_mask=1048571 if outside else 0
		camera.environment=c.environment
		camera.fov=(35 if focused else 58) if outside else 42
		camera.global_transform=tv.w.siege.view_pose() if outside else receiver_pose()
	camera.current=true
	var shot={}
	var words=""
	var codes=c.public.five_day.codes
	if time>=0 and time<end:
		shot=tv.Film.frame(time,codes)
		words=tv.Media.caption(time) if tv.Media.matches(codes) else legacy_phrase(shot)
	finder.programme(maxi(0,ceili((end-time)/tv.rate())),shot,tv.Film.shots(codes).size(),words,can_look(time),tv.w.siege.tap_strength(time))
	finder.tune(Feeds.NORTH if outside else channel,time,reduced,ceili(c.phone_power.level()) if mobile else -1,automatic)
	if previous!=channel or float(c.public.total_time)>=heartbeat: pulse()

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
	if tv.suspended: return
	var s=c.public.five_day.world.get("broadcast",{})
	var eligible=c.public.five_day.event=="D5-01" and not s.is_empty() and float(s.elapsed)<tv.LEAD+tv.duration()+tv.TAIL
	if not eligible or c.failure or c.paused: finish(); return
	if not attempted and not c.life_view.sleeping: start()
	if not active: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.global_position.distance_to(start_position)>.8: finish(); return
	if mobile and not tv.can_receive():
		finish(); c.message("手机直播中断，可到电视旁继续收看。"); return
	# A backgrounded client may have lost its heartbeat. Validate a new
	# session at the live time, without reopening the viewer or rewinding.
	if rejoin:
		rejoin=false
		c.request("five_broadcast","cinema","phone" if mobile else "")
		heartbeat=-1.
	c.ui.hide(); c.game.ui_block=true
	frame(float(s.elapsed))
