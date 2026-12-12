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
var caption: Label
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
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_R and not c.public.five_day.world.broadcast.finished:
			tv.read_instead(); return true
		if code in [KEY_C,KEY_ESCAPE]: finish(); return true
	return not event.is_action_pressed("fullscreen")

func options(parent: Control) -> CheckBox:
	var option=CheckBox.new(); option.text="固定机位"; option.tooltip_text="减弱电视运镜，改用固定机位切换"; option.button_pressed=reduced; parent.add_child(option)
	option.toggled.connect(func(value):
		reduced=value; var prefs=ConfigFile.new(); prefs.load(PREFS); prefs.set_value("camera","reduced_tv_motion",value); prefs.save(PREFS))
	return option

func start():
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
	var overlay=Control.new(); layer.add_child(overlay); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption=c.label("",19); overlay.add_child(caption); caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); caption.offset_left=32; caption.offset_top=18; caption.offset_right=-32; caption.offset_bottom=58
	subtitle_backing=ColorRect.new(); overlay.add_child(subtitle_backing); subtitle_backing.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); subtitle_backing.offset_top=-142; subtitle_backing.color=Color(.015,.022,.018,.93); subtitle_backing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	subtitle=c.label("",24); subtitle_backing.add_child(subtitle); subtitle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); subtitle.offset_left=42; subtitle.offset_right=-42; subtitle.offset_top=12; subtitle.offset_bottom=-8; subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.request("five_broadcast","cinema",""); heartbeat=float(c.public.total_time)+.2

func finish():
	if not active: return
	active=false
	if is_instance_valid(camera): camera.queue_free()
	if is_instance_valid(layer): layer.queue_free()
	camera=null; layer=null; subtitle=null; subtitle_backing=null; caption=null
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	c.ui.visible=saved_ui
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	c.request("five_broadcast","cinema_stop","")

func pose(at: Vector3,focus: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at((focus-at).normalized()),at)

func screen_pose(name: String,offset: float=1.15) -> Transform3D:
	for screen in tv.screens:
		if screen.name==name:
			var at=screen.node.to_global(screen.point)
			return pose(at+screen.front*offset,at)
	return Transform3D.IDENTITY

func frame(elapsed: float):
	var living=screen_pose("TV_03")
	var names=["TV_03_001","TV_FiveDaySouth","TV_04"]
	var room=int(c.Layout.assignment(c,c.game.multiplayer.get_unique_id()).room)
	var bedroom=screen_pose(names[room]); var transform=living
	if elapsed<tv.LEAD:
		if reduced: transform=bedroom if elapsed<2 else living
		else:
			var back=screen_pose(names[room],1.9)
			var below=back; below.origin.y=living.origin.y
			if elapsed<2: transform=bedroom.interpolate_with(back,smoothstep(0,2,elapsed))
			elif elapsed<4: transform=back.interpolate_with(below,smoothstep(2,4,elapsed))
			else: transform=below.interpolate_with(living,smoothstep(4,tv.LEAD,elapsed))
	elif elapsed>=tv.LEAD+tv.duration():
		# Final window viewpoint is supplied by the physical siege adapter.
		if tv.w.get("siege")!=null:
			var view=tv.w.siege.view_pose()
			transform=view if reduced else living.interpolate_with(view,smoothstep(tv.LEAD+tv.duration(),tv.LEAD+tv.duration()+3,elapsed))
	camera.global_transform=transform; camera.current=true
	var left=maxi(0,ceili(tv.LEAD+tv.duration()-elapsed))
	caption.text="R · 选段回看     /     C 或 Esc · 返回      %02d:%02d"%[left/60,left%60] if left>0 else "C / Esc · 返回"
	if elapsed<tv.LEAD: subtitle.text="清晨 · 供电恢复\n卧室电视转入国家应急广播。"
	elif elapsed<tv.LEAD+tv.duration():
		var shot=tv.Film.frame(elapsed-tv.LEAD,c.public.five_day.codes)
		subtitle.text=str(shot.subtitle)
	else: subtitle.text=""
	subtitle_backing.visible=not subtitle.text.is_empty()

func visuals():
	var s=c.public.five_day.world.get("broadcast",{})
	var eligible=c.public.five_day.event=="D5-01" and not s.is_empty() and float(s.elapsed)<tv.LEAD+tv.duration()+tv.TAIL
	if not eligible or c.failure or c.paused: finish(); return
	if not attempted and not c.life_view.sleeping: start()
	if not active: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.global_position.distance_to(start_position)>.8: finish(); return
	c.ui.hide(); c.game.ui_block=true
	if float(c.public.total_time)>=heartbeat:
		heartbeat=float(c.public.total_time)+.2; c.request("five_broadcast","cinema_pulse","")
	frame(float(s.elapsed))
