extends Control
## A photograph with a carbon slip underneath, then a real panel on 3F.
## Letters and lamps are redundant with the sounds; no tempo requirement.
const Visit=preload("res://scripts/campaign/visit_line.gd")
const Picture=preload("res://assets/clinic_2013/window_seat.png")
const Memo=preload("res://assets/clinic_2013/carbon.png")
const Rustle=preload("res://assets/audio/field/desk_paper.wav")
const FieldKey=preload("res://scripts/field_key.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Shade=preload("res://scripts/campaign/field_ink.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Answer=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D3-02/wheelchair"][1]
const MINT=Color("a5ebce")
const PAPER=Color("f6edd6")
const BACK=Color("101b1bea")
var ward
var c
var key=""
var previous=false
var camera: Camera3D
var layer: CanvasLayer
var sound=AudioStreamPlayer.new()
var voice=Voice.new()
var commands=[]
var slip=false
var reading=false
var was_ready=false
var typed=[]
var interval=0.
var waiting=0.
var trial=0
var replied=-1.
var heard=0
var page=0.
var hover=-1

func open(owner_ward,station: String):
	ward=owner_ward; c=ward.c; key=station
	name="VisitorLine" if key==Visit.KEY else "FactoryBus"
	previous=c.ui.visible
	c.services.notifications.clear_toast()
	c.game.ui_block=true; c.game.pointer.suspend(); c.ui.hide()
	layer=CanvasLayer.new(); layer.layer=121
	ward.props.add_child(layer); layer.add_child(self)
	theme=c.game.hud.theme
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(sound); sound.stream=Rustle; sound.bus="SFX"; sound.volume_db=-14.
	add_child(voice)
	if key==Visit.KEY:
		accessibility_name="探视分机。按 E 敲一到四下，听完两条线再按 A 或 D 接通。F 可重读留言。"
		camera=Camera3D.new()
		camera.name="FamilyIntercom"; camera.cull_mask=1048571
		camera.near=.02; camera.far=40.; camera.environment=c.environment
		ward.props.add_child(camera)
		ward.intercom.pose(camera,0.)
		camera.current=true
		trial=int(c.public.five_day.get("visit_line",{}).get("serial",0))
	else:
		accessibility_name="探视留言 006。厂车窗前的两个人。按 E 抽出照片下的留言。"
		sound.play()
	make_key("A","接甲线",choose.bind(0))
	make_key("E","试音",press)
	make_key("D","接乙线",choose.bind(1))
	make_key("F","看留言",review)
	make_key("Esc","离开",back)
	resized.connect(place)
	refresh()

func make_key(legend: String,word: String,callback: Callable):
	var button=FieldKey.new()
	add_child(button)
	button.configure(legend,word,callback)
	button.focus_mode=Control.FOCUS_NONE
	commands.append(button)

func refresh():
	var device=key==Visit.KEY
	var paired=ready_to_patch()
	var final=replied>=0.
	var sending=waiting>0. or playing()
	for i in [0,2]: commands[i].visible=paired
	var verb="抽出留言" if not slip else "记下暗号"
	if device:
		verb="放下" if reading else "返回病区" if final else "敲一下" if not paired else "重新试音"
	commands[1].rename_verb(verb)
	commands[1].visible=not device or not sending or final or reading
	commands[3].visible=device and not reading and not final
	commands[4].visible=not final and not reading
	was_ready=paired
	place()

func place():
	var width=0.
	for button in commands:
		if button.visible: width+=button.custom_minimum_size.x+6.
	var factor=minf(1.,maxf(.56,(size.x-22.)/maxf(width,1.)))
	var x=(size.x-width*factor)*.5+3.*factor
	for button in commands:
		if not button.visible: continue
		button.scale=Vector2.ONE*factor
		button.size=button.custom_minimum_size
		button.position=Vector2(roundf(x),size.y-18.-54.*factor)
		x+=(button.size.x+6.)*factor
	queue_redraw()

func close():
	if ward==null: return
	set_process(false); sound.stop(); voice.stop()
	ward.extension_view=null
	if is_instance_valid(camera):
		if get_viewport().get_camera_3d()==camera and is_instance_valid(c.game.local_player):
			var eye=c.game.local_player.camera
			if is_instance_valid(eye) and eye.is_inside_tree(): eye.current=true
		camera.queue_free()
	if is_instance_valid(c.ui): c.ui.visible=previous
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty()
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	ward=null
	layer.hide(); layer.queue_free()

func back():
	if reading: review()
	else: close()

func review():
	if ward==null or key!=Visit.KEY or replied>=0.: return
	reading=not reading
	page=0.; sound.play(); hover=-1
	mouse_default_cursor_shape=Control.CURSOR_ARROW
	refresh()

func key_input(event: InputEvent) -> bool:
	if event is InputEventMouse or event.is_action_pressed("fullscreen"): return false
	if not event is InputEventKey or not event.pressed or event.echo: return true
	var k=event.physical_keycode if event.physical_keycode else event.keycode
	match k:
		KEY_ESCAPE,KEY_Q: back()
		KEY_F: review()
		KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: press()
		KEY_A,KEY_LEFT,KEY_1,KEY_KP_1: choose(0)
		KEY_D,KEY_RIGHT,KEY_2,KEY_KP_2: choose(1)
	return true

func _gui_input(event):
	if ward==null or not event is InputEventMouse: return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		accept_event(); back(); return
	if key==Visit.NOTE or reading:
		if sheet().has_point(event.position) and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			accept_event(); press()
		return
	if replied>=0.: return
	var index=ward.intercom.pick(camera,event.position)
	if not ready_to_patch() and index!=1: index=-1
	if playing() or waiting>0.: index=-1
	if hover!=index:
		hover=index
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if hover>=0 else Control.CURSOR_ARROW
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		if index==1: press()
		elif index!=-1: choose(index>>1)

func playing() -> bool:
	return key==Visit.KEY and Visit.listening(c.public)

func ready_to_patch() -> bool:
	return key==Visit.KEY and not reading and trial>0 and typed.is_empty() and replied<0. and waiting<=0. and not playing()

func press():
	if ward==null: return
	if replied>=0.:
		close()
		return
	if reading:
		review()
		return
	if key==Visit.NOTE:
		if not slip:
			slip=true; page=0.; sound.play()
			accessibility_name="老钱，记得厂车那扇窗吗？你敲几下，我就跟着敲几下。末了我总要多敲一下。那一下，是说我也在。桂兰。"
			refresh()
		elif page>=.18:
			var chapter=c
			close()
			chapter.request("five_act","D3-02/visit_note/read",Visit.NOTE_STATION)
		return
	if playing() or waiting>0.: return
	if typed.is_empty(): typed.append(0)
	else:
		var millis=roundi(interval*1000.)
		if millis<Visit.MIN_GAP or millis>Visit.WAIT: return
		typed.append(int(typed.back())+millis)
	ward.intercom.tap(1)
	interval=0.
	if typed.size()==Visit.MAX_KNOCKS: send_knocks()
	else: refresh()

func send_knocks():
	var fields=PackedStringArray()
	for beat in typed: fields.append(str(beat))
	typed.clear()
	waiting=2.
	refresh()
	c.request("five_act","D3-02/visit_line/listen/"+",".join(fields),Visit.STATION)

func choose(side: int):
	if ward==null or not ready_to_patch(): return
	ward.intercom.tap(side*2)
	waiting=2.
	refresh()
	c.request("five_act","D3-02/visit_line/"+("A" if side==0 else "B")+"/"+str(trial),Visit.STATION)

func answer(delta: float):
	var f=c.public.five_day
	var real=Visit.result(f)==Visit.HOME
	if replied<0.:
		replied=0.; reading=false; hover=-1
		mouse_default_cursor_shape=Control.CURSOR_ARROW
		if not real: voice.play_line(Answer[0],Answer[1])
		refresh()
	replied+=delta
	if not c.five_day.tv.cinema.reduced:
		ward.intercom.pose(camera,smoothstep(.28,1.27,replied))
	if real and heard<f.visit_line.beats.size()+2 and replied>.17+.332*heard:
		ward.intercom.respond(Visit.original(f),heard==f.visit_line.beats.size()+1)
		heard+=1
	if replied>4.8 and not voice.active: close()

func _process(delta: float):
	if ward==null: return
	var p=c.game.local_player
	var f=c.public.get("five_day",{})
	if not is_instance_valid(p) or c.paused or c.failure or c.panel.visible or p.downed or p.captured or p.hidden or f.get("event","")!="D3-02" or not c.Reach.accessible(p,c.targets[key]):
		close(); return
	page+=delta
	if key==Visit.NOTE:
		if f.done.has("visit_note"): close()
		elif page<.45: queue_redraw()
		return
	if f.done.has("visit_line"):
		answer(delta)
		queue_redraw()
		return
	ward.intercom.pose(camera,0.)
	var current=int(f.get("visit_line",{}).get("serial",0))
	if trial!=current:
		trial=current; typed.clear(); waiting=0.; refresh()
	if waiting>0.:
		waiting=maxf(0.,waiting-delta)
		if waiting==0.: refresh()
	if not typed.is_empty():
		interval+=delta
		if interval*1000.>=Visit.WAIT: send_knocks()
	var can_press=reading or (not playing() and waiting<=0.)
	if was_ready!=ready_to_patch() or commands[1].visible!=can_press: refresh()
	queue_redraw()

func sheet() -> Rect2:
	var width=minf(855.,minf(size.x*.83,maxf(160.,size.y-195.)*1.5))
	return Rect2(Vector2((size.x-width)*.5,(size.y-width/1.5)*.5-10.),Vector2(width,width/1.5))

func draw_paper(image: Texture2D,centre: Vector2,extent: Vector2,angle: float,border: float):
	draw_set_transform(centre,angle,Vector2.ONE)
	var area=Rect2(-extent*.5,extent)
	Shade.shade(self,area.grow(border))
	if border>0.: draw_rect(area.grow(border),PAPER)
	draw_texture_rect(image,area,false)
	draw_set_transform(Vector2.ZERO)

func strip(line: String,base: float,color: Color=Ink.INK):
	var px=clampi(int((size.x-58.)/maxi(line.length(),1)),16,24)
	var w=minf(size.x-42.,ceilf(Ink.BODY.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+42.)
	var area=Rect2((size.x-w)*.5,base-24.,w,48.)
	Shade.shade(self,area)
	draw_rect(area,BACK)
	draw_line(area.position,area.position+Vector2(0,48),Ink.WARM,2.)
	draw_string(Ink.BODY,area.position+Vector2(6,32),line,HORIZONTAL_ALIGNMENT_CENTER,w-12.,px,color)

func archive():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0e1718d9"))
	var area=sheet()
	var center=area.get_center()
	var open=slip or reading
	var motion=0. if c.five_day.tv.cinema.reduced else 1.-smoothstep(0.,.315,page)
	draw_paper(Picture if open else Memo,center+Vector2(-.041,.012)*area.size,area.size*.965,-.076,7. if open else 0.)
	draw_paper(Memo if open else Picture,center+Vector2(0,24*motion),area.size,.011+.019*motion,0. if open else 11.)
	strip("探视留言单 006　／　桂兰留给老钱" if open else "204　建档窗口　／　照片下压着一张粉红联",32.,Ink.WARM)

func marks(at: Vector2,beats: Array,shown: int,hot: bool):
	var start=at.x-60.
	draw_line(Vector2(start-10.,at.y),Vector2(start+128.,at.y),Color(Ink.MUTED,.36),1.)
	for j in shown:
		# Keep short and long gaps legible without giving the extra tap
		# a special colour, a tick, or a "correct" marker.
		var u=float(beats[j]-beats[0])/(Visit.WAIT*(Visit.MAX_KNOCKS-1)+Visit.PAUSE)
		var point=Vector2(start+j*14.+62.*u,at.y)
		draw_circle(point,6.5 if hot and j==shown-1 else 4.6,Ink.WARM if hot else MINT,true,-1.,true)

func trace():
	var f=c.public.five_day
	var live=trial>0 and typed.is_empty() and waiting<=0.
	var words="敲一到四下，停手听回音。"
	if waiting>0.: words="接线中……"
	elif live: words="接哪条线给老钱？" if was_ready else "听两边。"
	var wide=minf(size.x-32.,652.)
	var panel=Rect2((size.x-wide)*.5,16.,wide,61.)
	Shade.shade(self,panel); draw_rect(panel,BACK)
	if live:
		var elapsed=Visit.elapsed(c.public)
		var order=ward.intercom.schedule
		if trial!=ward.intercom.serial: order=Visit.timetable(f)
		for side in 2:
			var offset=panel.get_center().x+(wide*.5-96.)*(-1 if side==0 else 1)
			var n=0
			for beat in order[side]:
				if beat<=elapsed: n+=1
			var hot=n>0 and elapsed-order[side][n-1]<162
			draw_string(Ink.BODY,Vector2(offset-90.,panel.position.y+38),"甲" if side==0 else "乙",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Ink.WARM if hot else Ink.INK)
			marks(Vector2(offset+18.,panel.get_center().y),order[side],n,hot)
	elif not typed.is_empty():
		var centre=panel.get_center()
		marks(centre,typed,typed.size(),interval<.145)
		draw_rect(Rect2(centre-Vector2(68.,-20.),Vector2(136.*(1.-interval*1000./Visit.WAIT),2.)),Ink.WARM)
		words=""
	if not words.is_empty():
		var w=maxf(1.,wide-384.) if live else wide
		draw_string(Ink.BODY,Vector2((size.x-w)*.5,panel.position.y+38),words,HORIZONTAL_ALIGNMENT_CENTER,w,20,Ink.INK)
	if hover!=-1 and not playing() and waiting<=0.:
		var target=camera.unproject_position(ward.intercom.to_global(ward.intercom.KEYS[hover]))
		var right=camera.unproject_position(ward.intercom.to_global(ward.intercom.KEYS[hover]+Vector3.RIGHT*.065))
		draw_arc(target,target.distance_to(right),0.,TAU,46,Ink.WARM,2.,true)

func _draw():
	if ward==null: return
	if key==Visit.NOTE or reading: archive()
	elif replied>=0.:
		var f=c.public.five_day
		var echo=Visit.result(f)==Visit.ECHO
		strip(Answer[1] if echo and replied<2.52 else Visit.reply(f),size.y-122.,Ink.WARM if echo else MINT)
	else: trace()
	for button in commands:
		if button.visible: draw_rect(Rect2(button.position,button.size*button.scale),BACK)
