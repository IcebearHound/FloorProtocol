extends Control
## A close sound, not a tracking radar. Only the person the swing was
## committed to gets this cue. Direction follows their current camera yaw.
const Pursuit=preload("res://scripts/campaign/five_day_pursuit.gd")
var bearing=0.0
var progress=0.0
var caption: Label
var releasing=false

func setup(c,screen):
	name="CloseCall"; mouse_filter=MOUSE_FILTER_IGNORE
	screen.add_child(self); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption=c.label("闪开",20); caption.autowrap_mode=TextServer.AUTOWRAP_OFF
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; caption.mouse_filter=MOUSE_FILTER_IGNORE
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color",Color("ffe1c3"))
	caption.add_theme_color_override("font_outline_color",Color("180b0b"))
	caption.add_theme_constant_override("outline_size",5)
	add_child(caption); hide()

func present(c,p,shown: bool):
	if not shown or p.downed or p.hidden or p.traversing or not c.five_day.enabled():
		hide(); return
	var best=INF; var source=null; var end=0.0
	var rows=c.public.five_day.get("world",{}).get("actors",{})
	for key in rows:
		var row=rows[key]
		if not row.has("tell") or row.phase=="left": continue
		var cue=row.tell
		if int(cue.id)!=p.peer_id or cue.phase=="hit": continue
		var seconds=float(cue.end)-float(c.public.total_time)
		var missed=cue.phase=="miss"
		if seconds<=0 or (missed and seconds<Pursuit.RECOVER-.26): continue
		var rank=seconds+(1.0 if missed else 0.0)
		if rank>=best: continue
		var body=c.five_day.actors.get(key)
		var reach=preload("res://scripts/campaign/return_receipt.gd").RANGE if row.get("printing",false) else 2.85
		if not is_instance_valid(body) or body.global_position.distance_to(p.global_position)>reach: continue
		if not c.game.clear_line(body.global_position+Vector3.UP,p.global_position+Vector3.UP): continue
		source=body; best=rank; end=seconds; releasing=missed
	if source==null: hide(); return
	var to=source.global_position-p.global_position
	bearing=Vector2(to.x,to.z).angle()+p.yaw
	progress=clampf((Pursuit.RECOVER-end)/.26 if releasing else 1-end/Pursuit.TELL,0,1)
	caption.visible=not releasing
	# Keep the reticle clear and leave the interaction lane at +75 for E.
	caption.size=Vector2(84,36); caption.position=size*.5+Vector2(-42,24)
	show(); queue_redraw()

func _draw():
	# Keep the centre of the sound direction open: the face that is
	# telegraphing a movement is often exactly on this part of the arc.
	var radius=lerpf(119,158,progress) if releasing else lerpf(162,119,progress)
	var gap=.25+.06*progress
	var length=.31-.08*progress
	var alpha=(1.0-progress)*.7 if releasing else 1.0
	var ink=Color("ec7155").lerp(Color("ffcea5"),progress)
	var mid=size*.5
	if not releasing:
		var panel=caption.get_rect()
		draw_rect(panel,Color("220e0cd9"))
		for side in [-1,1]:
			var tip=panel.get_center()+Vector2(side*(29.+7.*progress),0)
			draw_polyline(PackedVector2Array([tip+Vector2(-side*5,-7),tip,tip+Vector2(-side*5,7)]),ink,2.2,true)
		draw_rect(Rect2(panel.position.x,panel.end.y-2,panel.size.x*progress,2),ink)
	for side in [-1,1]:
		var start=bearing+side*gap
		var end=start+side*length
		for stroke in [[9.0,Color(.08,.01,.01,.46*alpha)],[4.8,Color(ink,alpha)],[1.4,Color(1,.93,.78,alpha)]]:
			draw_arc(mid,radius,start,end,18,stroke[1],stroke[0],true)
		var angle=end+side*.065
		draw_line(mid+Vector2.from_angle(angle)*(radius-3),mid+Vector2.from_angle(angle)*(radius+4),Color(ink,alpha),2.5,true)
