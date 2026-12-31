extends VBoxContainer
## One continuous timebase on the desk and the handset. Frame indices are
## indices in the host's clip even if a particular image cannot be read.
const Motion=preload("res://scripts/campaign/porch_motion.gd")
const Evidence=Motion.Evidence
const KeyFace=preload("res://scripts/campaign/motion_key.gd")
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const BLUE=Color("62daff")
const ALERT=Color("ff924d")
const LIGHT=Color("eef8ff")
const BASE=Color("08101a")
const PAD=14.
signal identified(proof: String)
var feed: TextureRect
var glass: Control
var caption: Label
var track: Control
var toggle_key: KeyFace
var sound
var leave_mode: Callable
var rows=[]
var stamps=PackedFloat64Array()
var duration=0.
var cursor=0.
var index=-1
var playing=true
var dragging=false
var credited=false
var ready_to_mark=false
var scan=[]
var awaiting=0.
var message=""
var pointer=Vector2(-1,-1)
var hover=-1.
var focus_box=-1
var cache={}
var image: ImageTexture
var framed=AtlasTexture.new()
var window=Motion.FIELD
var route_bounds=Rect2()
var paths=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
var traces=[PackedColorArray(),PackedColorArray(),PackedColorArray()]
var highlights=[]
var track_plate=Desk.Glass.plate(Color("111e2d"),9)
var tag_plate=Desk.Glass.plate(BASE,4)
var retry_view=false
var waiting="先用通讯录回拨社区"
var skip_hold

func build(c,inline_clip: bool,leave: Callable):
	name="MotionRecognition"
	leave_mode=leave
	sound=c.game.get("sound")
	if inline_clip:
		c.switchboard.add_child(self)
	else:
		var frame=Desk.Glass.plate(BASE,12,12)
		frame.shadow_size=20
		frame.shadow_color=Color("000000a6")
		c.panel.theme=Ink.THEME
		c.panel.add_theme_stylebox_override("panel",frame)
		# Keep the speaking lane below the visor free.
		var extent=c.panel.get_parent().size
		c.panel.size=Vector2(minf(1100.,extent.x-44.),minf(700.,extent.y-154.))
		c.panel.position=Vector2((extent.x-c.panel.size.x)*.5,18.)
		c.panel_body.size_flags_vertical=SIZE_EXPAND_FILL
		c.panel_body.add_child(self)
	size_flags_horizontal=SIZE_EXPAND_FILL
	size_flags_vertical=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",7)
	feed=TextureRect.new()
	feed.name="MotionFeed"
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	feed.size_flags_vertical=SIZE_EXPAND_FILL
	feed.mouse_filter=MOUSE_FILTER_IGNORE
	feed.custom_minimum_size.y=206.
	add_child(feed)
	glass=Control.new()
	glass.name="OpticalTargets"
	feed.add_child(glass)
	glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glass.mouse_default_cursor_shape=CURSOR_CROSS
	glass.draw.connect(draw_glass)
	skip_hold=preload("res://scripts/media_skip.gd").mount(glass,c.game,skip_tape,toggle)
	glass.gui_input.connect(point_input)
	glass.mouse_exited.connect(func(): pointer=Vector2(-1,-1); glass.queue_redraw())
	track=Control.new()
	track.name="MotionTimeline"
	track.custom_minimum_size.y=84.
	track.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	track.accessibility_name="运动轨迹，拖动定位，方向键逐帧"
	add_child(track)
	track.draw.connect(draw_track)
	track.resized.connect(rebuild_track)
	track.gui_input.connect(track_input)
	track.mouse_exited.connect(func(): hover=-1.; track.queue_redraw())
	var bar=HBoxContainer.new()
	bar.add_theme_constant_override("separation",7)
	add_child(bar)
	KeyFace.new().install(bar,"previous",step.bind(-1))
	toggle_key=KeyFace.new()
	toggle_key.install(bar,"pause",toggle)
	KeyFace.new().install(bar,"next",step.bind(1))
	caption=c.label("",18)
	caption.autowrap_mode=TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal=SIZE_EXPAND_FILL
	bar.add_child(caption)
	KeyFace.new().install(bar,"live" if inline_clip else "close",leave)
	describe()

func sync(clip: Dictionary,allowed: bool,done: bool,hint: String):
	var source=clip.get("frames",[])
	var grew=source.size()!=stamps.size()
	rows=source
	if grew:
		# A partial recording can be opened before the last batch arrives.
		# Append times without seeking or starting a second investigation.
		for i in range(stamps.size(),rows.size()):
			var area=Motion.area(rows[i])
			if area.has_area(): route_bounds=area if not route_bounds.has_area() else route_bounds.merge(area)
		duration=Motion.timebase(rows,stamps)
		rebuild_track()
		if not rows.is_empty():
			window=Motion.framing(route_bounds)
			if image: update_crop()
	var was_done=credited
	var was_ready=ready_to_mark
	var changed=grew or ready_to_mark!=allowed or done!=credited or waiting!=hint
	if waiting!=hint or ready_to_mark!=allowed: message=""
	waiting=hint
	ready_to_mark=allowed
	if not allowed:
		# A teammate can file the scan or answer the door while the request
		# is in flight. Retire it rather than prompting an impossible retry.
		awaiting=0.
		retry_view=false
	credited=done
	scan=clip.get("scan",[])
	if done and (not was_done or scan.size()==2 and grew and int(scan[0])<rows.size() and index<0):
		awaiting=0.
		message=""
		if scan.size()==2 and int(scan[0])<rows.size():
			select(int(scan[0]))
			if was_ready and is_instance_valid(sound): sound.effect("recorder_arm",-15)
	if index<0 and not rows.is_empty():
		display(0)
		skip_hold.hint()
	if changed: redraw()

func frame_at(seconds: float) -> int:
	return clampi(stamps.bsearch(seconds,false)-1,0,rows.size()-1)

func set_playing(run: bool):
	if playing==run: return
	playing=run
	toggle_key.show_face("pause" if run else "play")

func select(i: int):
	if rows.is_empty(): return
	skip_hold.reset()
	set_playing(false)
	i=clampi(i,0,rows.size()-1)
	cursor=stamps[i]
	display(i)
	redraw()

func step(direction: int):
	select(index+direction)

func seek(seconds: float):
	if rows.is_empty(): return
	skip_hold.reset()
	set_playing(false)
	cursor=clampf(seconds,0.,duration)
	display(frame_at(cursor))
	redraw()

func restart():
	if rows.is_empty(): return
	skip_hold.reset()
	cursor=0.
	display(0)
	set_playing(true)
	redraw()

func skip_tape():
	seek(duration)

func toggle():
	if rows.is_empty(): return
	skip_hold.reset()
	if not playing and cursor>=duration: restart(); return
	set_playing(not playing)
	redraw()

func advance(delta: float):
	if awaiting>0.:
		awaiting=maxf(0.,awaiting-delta)
		if awaiting<=0. and not credited:
			retry_view=true
			message="未收到回执，请再点一次异常框"
			redraw()
	if not playing or rows.is_empty(): return
	# A short automatic slow pass, never a pause or an automatic award.
	var speed=.75 if anomaly() else 1.
	cursor=fposmod(cursor+delta*speed,duration)
	var next=frame_at(cursor)
	if next!=index:
		display(next)
		redraw()
	else: track.queue_redraw()

func display(i: int):
	if i==index: return
	index=i
	focus_box=-1
	message=""
	var shot=Motion.exposure(rows,i,cache)
	if not shot:
		feed.texture=null
		message="这一帧读不到，请换一帧"
		return
	if image and image.get_size()==Vector2(shot.get_size()) and image.get_format()==shot.get_format():
		image.update(shot)
	else:
		image=ImageTexture.create_from_image(shot)
		framed.atlas=image
		framed.filter_clip=true
	update_crop()
	feed.texture=framed

func update_crop():
	framed.region=Rect2(window.position*image.get_size()/Evidence.SIZE,window.size*image.get_size()/Evidence.SIZE)

func image_rect() -> Rect2:
	var extent=Evidence.SIZE*minf(glass.size.x/384.,glass.size.y/216.)
	return Rect2((glass.size-extent)*.5,extent)

func boxes() -> Array:
	if index<0 or not feed.texture: return []
	return Evidence.still_boxes(rows[index],true)

func anomaly() -> bool:
	return index>=0 and feed.texture!=null and Motion.abnormal(rows[index])

func mark(point: Vector2):
	if not is_visible_in_tree() or not feed.is_visible_in_tree() or not feed.texture or awaiting>0. or credited: return
	set_playing(false)
	var pixel=point.floor()
	var hit=Evidence.hit_box(boxes(),pixel)
	if not ready_to_mark: message=waiting
	elif hit<0: message="单击异常人影的框内"
	elif not anomaly(): message="这一帧没有异常，拖动时间轴再看"
	else:
		awaiting=3.
		message=""
		identified.emit("motion:%d:%d:%d"%[index,int(pixel.x),int(pixel.y)])
	redraw()

func point_input(event: InputEvent):
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var rect=image_rect()
	pointer=(event.position-rect.position)/rect.size if rect.has_point(event.position) else Vector2(-1,-1)
	focus_box=-1
	glass.queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if pointer.x>=0.: mark(window.position+pointer*window.size)
			MOUSE_BUTTON_RIGHT: toggle()
			MOUSE_BUTTON_WHEEL_UP: step(-1)
			MOUSE_BUTTON_WHEEL_DOWN: step(1)
		glass.accept_event()

func track_input(event: InputEvent):
	if rows.is_empty() or not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	hover=clampf((event.position.x-PAD)/maxf(1.,track.size.x-2.*PAD),0.,1.)*duration
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed
			seek(hover)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			step(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif dragging:
		dragging=bool(event.button_mask&MOUSE_BUTTON_MASK_LEFT)
		if dragging: seek(hover)
	track.queue_redraw()
	track.accept_event()

func key_input(event: InputEvent) -> bool:
	if not rows.is_empty() and cursor<duration and skip_hold.handle(event): return true
	if not is_visible_in_tree() or not event is InputEventKey or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key not in [KEY_SPACE,KEY_R,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]: return false
	if not event.pressed or (event.echo and key not in [KEY_LEFT,KEY_RIGHT]): return true
	match key:
		KEY_ESCAPE: leave_mode.call()
		KEY_R: restart()
		KEY_SPACE: toggle()
		KEY_LEFT,KEY_RIGHT: step(-1 if key==KEY_LEFT else 1)
		KEY_A,KEY_D:
			var rects=boxes()
			if not rects.is_empty():
				set_playing(false)
				focus_box=posmod(focus_box+(1 if key==KEY_D else -1),rects.size()) if focus_box>=0 else 0
				redraw()
		KEY_ENTER,KEY_KP_ENTER:
			if focus_box>=0: mark(boxes()[focus_box].get_center())
	return true

func redraw():
	describe()
	track.queue_redraw()
	glass.queue_redraw()

func describe():
	var line=message
	if rows.is_empty(): line=waiting if not waiting.is_empty() else "正在读取门前录像…"
	elif awaiting>0.: line="正在核验…"
	elif credited: line="已识别  ·  三人形态异常" if scan.size()==2 else "已留存  ·  门前录像"
	elif line.is_empty():
		if not ready_to_mark: line=waiting
		elif focus_box>=0: line="A / D  切换目标     Enter  识别"
		elif anomaly(): line="形态异常  ·  单击任一橙色框"
		else: line="拖动时间轴找异常    ← →  逐帧"
	caption.text=line
	caption.add_theme_color_override("font_color",BLUE if credited else Desk.HISTORY if anomaly() else LIGHT)

func draw_glass():
	var field=image_rect()
	if not field.has_area(): return
	var rects=boxes()
	var hot=focus_box if focus_box>=0 else Evidence.hit_box(rects,window.position+pointer*window.size)
	var peak=anomaly()
	var stored=scan.size()==2 and int(scan[0])==index
	var accent=ALERT if peak and not stored else BLUE
	var scale_px=field.size/window.size
	for i in rects.size():
		var box=Rect2(field.position+(rects[i].position-window.position)*scale_px,rects[i].size*scale_px)
		var locked=stored and int(scan[1])==i
		var color=LIGHT if i==hot or locked else accent
		var weight=3. if locked or i==hot else 2.
		var length=minf(13.,box.size.x*.32)
		if i==hot or locked: glass.draw_rect(box,Color(accent,.12))
		glass.draw_rect(box,Color(color,.38 if peak else .20),false,1.)
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var anchor=(box.get_center()+box.size*.5*corner).round()
			var path=PackedVector2Array([anchor-Vector2(corner.x*length,0),anchor,anchor-Vector2(0,corner.y*length)])
			glass.draw_polyline(path,Color(BASE,.85),weight+2.,true)
			glass.draw_polyline(path,color,weight,true)
	# One caption for the group, not three overlapping head labels.
	if not rects.is_empty() and (peak or stored):
		var area=Motion.area(rows[index])
		var tag="已锁定" if stored else "形态异常"
		var center=field.position+(area.get_center()-window.position)*scale_px
		var y=field.position.y+(area.position.y-window.position.y)*scale_px.y
		var width=tag.length()*17.+24.
		var x=clampf(center.x-width*.5,field.position.x+4.,field.end.x-width-4.)
		var pos=Vector2(x,maxf(field.position.y+3.,y-33.)).round()
		glass.draw_style_box(tag_plate,Rect2(pos,Vector2(width,27)))
		glass.draw_string(Ink.BODY,pos+Vector2(0,20),tag,HORIZONTAL_ALIGNMENT_CENTER,width,17,accent)
	# Coarse optics and cool edge ticks, without tinting the measured shot.
	for side in [field.position.x,field.end.x-3]:
		glass.draw_line(Vector2(side,field.position.y),Vector2(side,field.position.y+19),accent,3.)
		glass.draw_line(Vector2(side,field.end.y-19),Vector2(side,field.end.y),accent,3.)

func timecode(seconds: float) -> String:
	var stamp=roundi(seconds*100.)
	return "%02d:%02d.%02d"%[stamp/6000,(stamp/100)%60,stamp%100]

# Cache the path geometry, not rendered frames. One pass per batch/resize,
# three strokes per draw; dragging and a moving playhead need no reprojection.
func rebuild_track():
	highlights.clear()
	for j in 3:
		paths[j].clear()
		traces[j].clear()
	if duration<=0. or track.size.x<=2.*PAD: return
	var pixels=(track.size.x-2.*PAD)/duration
	var lit=false
	for i in rows.size():
		var row=rows[i]
		var x=PAD+stamps[i]*pixels
		var hot=Motion.abnormal(row)
		if hot and not lit: highlights.append(Vector2(x,track.size.x-PAD))
		if not hot and lit: highlights[-1].y=x
		lit=hot
		var points=row.get("subjects",[])
		var previous=rows[maxi(i-1,0)].get("subjects",[])
		for j in 3:
			var speed=0.
			if i>0 and points.size()==3 and previous.size()==3:
				var a=Vector2(points[j][0],points[j][1])
				var b=Vector2(previous[j][0],previous[j][1])
				speed=a.distance_to(b)/maxf(.001,stamps[i]-stamps[i-1])
			var lift=clampf(speed*.056+float(row.get("extension",0.))*5.6,0.,8.)
			var y=46.+10.*j-lift
			paths[j].append(Vector2(x,y))
			traces[j].append(Desk.HISTORY if hot else Color(BLUE,.78 if points.size()==3 else .23))
			if i==rows.size()-1:
				paths[j].append(Vector2(track.size.x-PAD,y))
				traces[j].append(traces[j][-1])
	track.queue_redraw()

func draw_track():
	var width=track.size.x
	var span=width-2.*PAD
	if span<10.: return
	var center=Vector2(PAD,23)
	var tint=ALERT if anomaly() and not credited else BLUE
	track.draw_style_box(track_plate,Rect2(Vector2.ZERO,track.size))
	track.draw_texture_rect(Desk.Symbols.glyph("pulse"),Rect2(12,4,26,25),false,tint)
	var label="门前  /  运动物体识别" if width>=560. else "运动物体识别"
	track.draw_string(Ink.BODY,Vector2(45,23),label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,LIGHT)
	if duration<=0.: return
	var xscale=span/duration
	var head=PAD+cursor*xscale
	if width>=640.:
		var state="回放   ×0.75" if playing and anomaly() else "回放   ×1.0" if playing else "已暂停"
		track.draw_string(Ink.BODY,center,state,HORIZONTAL_ALIGNMENT_CENTER,span,15,tint)
	track.draw_string(Ink.INDEX,center,timecode(cursor)+"   /   "+timecode(duration),HORIZONTAL_ALIGNMENT_RIGHT,span,17,LIGHT)
	# The amber region is a continuous interval of measured extension,
	# independent of monitor refresh rate and capture jitter.
	track.draw_rect(Rect2(PAD,37,span,32),Color("0a131e"))
	track.draw_rect(Rect2(PAD,37,head-PAD,32),Color(BLUE,.08))
	for interval in highlights:
		track.draw_rect(Rect2(interval.x,37,interval.y-interval.x,32),Color(ALERT,.2))
		track.draw_line(Vector2(interval.x,36),Vector2(interval.y,36),ALERT,2.)
	for j in 3:
		if paths[j].size()>=2: track.draw_polyline_colors(paths[j],traces[j],1.7,true)
	for i in range(0,int(duration*4.)+1):
		var x=roundf(PAD+i*.25*xscale)
		track.draw_line(Vector2(x,72),Vector2(x,81 if i%4==0 else 76),Desk.FAINT,1.)
	if scan.size()==2 and int(scan[0])<stamps.size():
		var x=PAD+stamps[int(scan[0])]*xscale
		track.draw_circle(Vector2(x,75),4.,BLUE,true,-1,true)
	if hover>=0. and not dragging:
		var x=PAD+hover*xscale
		track.draw_line(Vector2(x,33),Vector2(x,80),Color(LIGHT,.6),1.5)
		var left=clampf(x-48,0.,width-96.)
		track.draw_style_box(tag_plate,Rect2(left,-27,96,27))
		track.draw_string(Ink.INDEX,Vector2(left,-7),timecode(hover),HORIZONTAL_ALIGNMENT_CENTER,96,16,LIGHT)
	track.draw_line(Vector2(head,33),Vector2(head,79),LIGHT,2.5,true)
	track.draw_colored_polygon(PackedVector2Array([Vector2(head-6,31),Vector2(head+6,31),Vector2(head,39)]),LIGHT)
