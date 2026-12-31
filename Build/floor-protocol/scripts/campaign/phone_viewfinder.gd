extends Control
## Viewfinder ink lives above the live preview, never in the photo texture.
## Native buttons own hover, press and release; turning the camera owns aim.
const Ink=preload("res://scripts/registry_skin.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const INK=Color("faf8f2")
const GOLD=Color("ffcd73")
const NIGHT=Color("101114")
const HEAT=[Color("101747"),Color("49306c"),Color("a52a64"),Color("e45038"),Color("ffb34e"),Color("ffffd5")]
const Pad=preload("res://scripts/pad_caps.gd")
const LENS_PAD={"Esc":"B","Tab":"LB","T":"X","Z":"Y","P":"RT","C":"←","G":"→","V":"↑"}
const KEYS={KEY_ESCAPE:["Esc","返回"],KEY_TAB:["Tab","收起"],KEY_T:["T","热成像"],KEY_Z:["Z","变焦"],KEY_P:["P","拍摄"],KEY_C:["C","翻转"],KEY_G:["G","相册"],KEY_V:["V","录像"]}
var sensor
var buttons={}
var status: Control
var clock=""
var aim=false
var calibrating=false
var thumb: Texture2D
var contact=preload("res://scripts/campaign/contact_flag.gd").new()
var message=""
var problem=false
var expires=0
var shade=GradientTexture2D.new()
var gesture=[]

func setup(owner_camera):
	sensor=owner_camera
	Pad.watch(queue_redraw)
	name="ViewfinderControls"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.16,.7,1.])
	shade.gradient.colors=PackedColorArray([Color(NIGHT,.82),Color(NIGHT,0.),Color(NIGHT,0.),Color(NIGHT,.94)])
	shade.fill_from=Vector2.ZERO; shade.fill_to=Vector2.DOWN
	shade.width=2; shade.height=256
	status=preload("res://scripts/campaign/phone_status.gd").new()
	status.phone=sensor.phone
	add_child(status)
	status.mouse_filter=MOUSE_FILTER_IGNORE
	var empty=StyleBoxEmpty.new()
	for key in KEYS:
		var button=Button.new()
		button.name="Lens"+KEYS[key][0]
		button.focus_mode=FOCUS_NONE
		button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		button.accessibility_name=KEYS[key][1]
		if key==KEY_P: button.tooltip_text="拍摄  ·  左键 / P / Enter"
		for state in ["normal","pressed","hover","hover_pressed","disabled"]:
			button.add_theme_stylebox_override(state,empty)
		add_child(button); buttons[key]=button
		button.button_down.connect(arm.bind(key))
		button.pressed.connect(commit.bind(key))
		button.mouse_entered.connect(queue_redraw); button.mouse_exited.connect(queue_redraw)
		button.button_down.connect(queue_redraw); button.button_up.connect(queue_redraw)
	resized.connect(layout)
	contact.attach(self)
	layout()
	if not sensor.photos.is_empty():
		var path=sensor.album.path_join(str(sensor.photos.front().file))
		if FileAccess.file_exists(path): thumbnail(Image.load_from_file(path))
	refresh()

func intent(key: int) -> Array:
	# Navigation still works while a shot finishes. Lens controls, however,
	# must refer to the same camera and recording as when pressed.
	if key in [KEY_ESCAPE,KEY_TAB,KEY_G]: return [key]
	if key==KEY_P: return [key,sensor.generation,sensor.busy,sensor.selected]
	if key==KEY_V: return [key,sensor.generation,sensor.clip.output]
	return [key,sensor.generation]

func arm(key: int):
	gesture=intent(key)

func commit(key: int):
	if not is_visible_in_tree() or sensor.finder!=self or gesture!=intent(key): return
	gesture=[]
	sensor.command(key)

func layout():
	var center=size.x*.5
	status.position=Vector2(size.x-286,33)
	for key in [KEY_ESCAPE,KEY_TAB]:
		var button=buttons[key]
		button.position=Vector2(36 if key==KEY_ESCAPE else size.x-148,22)
		button.size=Vector2(112,46)
	var step=minf(130.,size.x*.093)
	buttons[KEY_V].position=Vector2(162,22)
	buttons[KEY_V].size=Vector2(146,46)
	var index=-2
	for key in [KEY_T,KEY_Z,KEY_P,KEY_C,KEY_G]:
		var button=buttons[key]
		button.size=Vector2(step-8,114)
		button.position=Vector2(center+index*step-button.size.x*.5,size.y-135)
		index+=1
	queue_redraw()

func ui_hit(point: Vector2) -> bool:
	if contact.visible and contact.get_global_rect().has_point(point): return true
	for button in buttons.values():
		if button.get_global_rect().has_point(point): return true
	return false

func thumbnail(photo: Image):
	if not photo or photo.is_empty(): return
	var side=mini(photo.get_width(),photo.get_height())
	var square=photo.get_region(Rect2i((photo.get_size()-Vector2i.ONE*side)/2,Vector2i.ONE*side))
	square.resize(96,96,Image.INTERPOLATE_BILINEAR)
	thumb=ImageTexture.create_from_image(square)
	queue_redraw()

func saved(photo: Image):
	message=""
	var previous=thumb
	thumbnail(photo)
	contact.expose(previous)

func notify(text: String,error: bool=false):
	message=text; problem=error
	expires=Time.get_ticks_msec()+(3700 if error else 1900)
	queue_redraw()

func refresh():
	clock=sensor.phone.time_text()
	aim=sensor.phone.c.game.pointer.gameplay()
	calibrating=sensor.thermal and not sensor.thermal_scene.is_ready()
	buttons[KEY_V].accessibility_name="停止录像" if sensor.clip.output else "开始录像"
	contact.sample()
	queue_redraw()

func _process(_delta):
	if not is_instance_valid(sensor) or not sensor.live or sensor.finder!=self: return
	if not message.is_empty() and Time.get_ticks_msec()>=expires:
		message=""; queue_redraw()
	if sensor.phone.time_text()!=clock or sensor.phone.c.game.pointer.gameplay()!=aim or (sensor.thermal and not sensor.thermal_scene.is_ready())!=calibrating:
		refresh()
	contact.tick()
	if calibrating or sensor.clip.output: queue_redraw()

func text(at: Vector2,value: String,px: int,tint=INK,font=Ink.BODY):
	var w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin=(at+Vector2(-w*.5,(font.get_ascent(px)-font.get_descent(px))*.5)).round()
	draw_string(font,origin+Vector2.DOWN,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(NIGHT,.7))
	draw_string(font,origin,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func panel(at: Vector2,extent: Vector2,ink: Color,radius: int=8,stroke: Color=Color.TRANSPARENT):
	var box=StyleBoxFlat.new()
	box.bg_color=ink; box.set_corner_radius_all(radius)
	if stroke.a>0: box.border_color=stroke; box.set_border_width_all(1)
	draw_style_box(box,Rect2((at-extent*.5).round(),extent))

func shortcut(at: Vector2,key: String,title: String,ink: Color):
	if Pad.active: key=LENS_PAD.get(key,key)
	var w=Ink.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var width=38. if key.length()>1 else 25.
	var badge=at-Vector2((w+8)*.5,0)
	panel(badge,Vector2(width,24),Color(NIGHT,.53),5,Color(ink,.57))
	text(badge,key,14,ink)
	text(at+Vector2((width+8)*.5,0),title,17,ink)

func palette(rect: Rect2):
	for i in 60:
		var t=i*(HEAT.size()-1.)/60.
		var tone=HEAT[int(t)].lerp(HEAT[int(t)+1],t-int(t))
		draw_rect(Rect2(rect.position+Vector2(0,rect.size.y*(59-i)/60.),Vector2(rect.size.x,rect.size.y/60.+.5)),tone)

func dial(key: int):
	var b=buttons[key]
	var hit=not aim and b.is_hovered()
	var active=(key==KEY_T and sensor.thermal) or (key==KEY_Z and sensor.zoom>1.) or (key==KEY_C and sensor.front)
	var ink=GOLD if hit or active else INK
	var at=b.position+b.size*.5
	if key==KEY_V:
		var running=sensor.clip.output!=null
		panel(at,b.size,Color("9f2735") if running else Color(NIGHT,.74),22,Color(ink,.5 if hit else .26))
		if running:
			draw_rect(Rect2(at+Vector2(-57,-6),Vector2(12,12)),INK)
			shortcut(at+Vector2(12,0),"V","停止 %02d"%(sensor.clip.elapsed()/1000),ink)
		else:
			draw_circle(at+Vector2(-48,0),7,Color("ff555f"),true,-1,true)
			shortcut(at+Vector2(10,0),"V","录像",ink)
		return
	if key in [KEY_ESCAPE,KEY_TAB]:
		panel(at,b.size,Color(NIGHT,.8 if hit else .45),22,Color(ink,.55 if hit else .22))
		shortcut(at,KEYS[key][0],KEYS[key][1],ink)
		return
	at.y-=12
	if b.button_pressed and not aim: at.y+=2
	if key==KEY_P:
		draw_circle(at,42,Color(NIGHT,.52),true,-1,true)
		draw_arc(at,38,0,TAU,64,ink,3,true)
		draw_circle(at,24 if sensor.busy or b.button_pressed else 31,Color(ink,.65) if sensor.busy else ink,true,-1,true)
		if sensor.busy: draw_rect(Rect2(at-Vector2(8,8),Vector2(16,16)),NIGHT)
	else:
		draw_circle(at,31,Color(NIGHT,.68),true,-1,true)
		draw_arc(at,31,0,TAU,64,Color(ink,.88 if hit or active else .32),2 if hit or active else 1,true)
		match key:
			KEY_T:
				for i in 5:
					var h=[13,24,33,21,15][i]
					draw_line(at+Vector2(i*7-14,-h*.5),at+Vector2(i*7-14,h*.5),HEAT[i+1],4,true)
			KEY_Z:
				text(at,"%.0f×"%sensor.zoom,25,ink,Ink.INDEX)
			KEY_C:
				for i in [-1,1]:
					var start=0. if i==1 else PI
					draw_arc(at,16,start+.15,start+PI-.2,24,ink,2.3,true)
					var end=at+Vector2(-16,3)*i
					draw_polyline(PackedVector2Array([end+Vector2(-5,8)*i,end,end+Vector2(8,5)*i]),ink,2.3,true)
				draw_circle(at,4,ink,true,-1,true)
			KEY_G:
				var rect=Rect2(at-Vector2(18,18),Vector2(36,36))
				if thumb: draw_texture_rect(thumb,rect,false)
				else:
					draw_circle(at+Vector2(6,-7),3,ink,true,-1,true)
					draw_polyline(PackedVector2Array([at+Vector2(-16,10),at+Vector2(-6,-2),at+Vector2(0,5),at+Vector2(5,1),at+Vector2(17,14)]),ink,2,true)
				draw_rect(rect,ink,false,2.,true)
	shortcut(at+Vector2(0,57),KEYS[key][0],KEYS[key][1],ink)

func _draw():
	if not is_instance_valid(sensor) or buttons.is_empty(): return
	draw_texture_rect(shade,Rect2(Vector2.ZERO,size),false)
	var mid=size*.5
	var accent=GOLD if not sensor.thermal else Color("ff9d71")
	var corners=Vector2(mid.x-56,mid.y-164)
	for x in [-1,1]:
		for y in [-1,1]:
			var p=mid+corners*Vector2(x,y)
			draw_polyline(PackedVector2Array([p-Vector2(30*x,0),p,p-Vector2(0,30*y)]),Color(INK,.65),2,true)
	var focus=Vector2(32,24)
	for x in [-1,1]:
		for y in [-1,1]:
			var p=mid+focus*Vector2(x,y)
			var tick=PackedVector2Array([p-Vector2(11*x,0),p,p-Vector2(0,11*y)])
			draw_polyline(tick,Color(NIGHT,.5),3.5,true); draw_polyline(tick,accent,1.7,true)
	draw_circle(mid,2,accent,true,-1,true)
	# Lens readouts stay out of the optical image and the saved photograph.
	var title=Vector2(mid.x,45)
	panel(title,Vector2(226,44),Color(NIGHT,.76),22)
	draw_texture_rect(Glass.glyph("camera"),Rect2(title+Vector2(-96,-15),Vector2(30,30)),false,accent)
	text(title+Vector2(-31,0),"热成像" if sensor.thermal else "照片",19,accent)
	draw_line(title+Vector2(13,-9),title+Vector2(13,9),Color(INK,.36))
	text(title+Vector2(58,0),"前置" if sensor.front else "后置",17)
	text(Vector2(size.x-333,44),clock,21,INK,Ink.INDEX)
	for key in buttons: dial(key)
	var count=sensor.photos.size()
	var origin=Vector2(62,size.y-72)
	panel(origin+Vector2(51,0),Vector2(154,64),Color(NIGHT,.45),12)
	text(origin+Vector2(32,-10),"%02d / 60"%count,20,Ink.RED if count>=60 else INK,Ink.INDEX)
	text(origin+Vector2(88,-9),"张",15)
	for i in 12: draw_rect(Rect2(origin+Vector2(-4+10*i,12),Vector2(7,5)),GOLD if count>i*5 else Color(INK,.32))
	if Pad.active: shortcut(Vector2(size.x-120,size.y-69),"RS","取景",INK)
	elif aim: shortcut(Vector2(size.x-120,size.y-69),"F1","释放鼠标",INK)
	else: preload("res://scripts/field_prompt.gd").paint(self,Vector2(size.x-192,size.y-92),"鼠标左键","继续取景")
	if sensor.thermal:
		var loc=Vector2(size.x-90,mid.y)
		panel(loc,Vector2(104,264),Color(NIGHT,.75),14)
		text(loc-Vector2(0,106),"模拟 °C",17)
		palette(Rect2(loc+Vector2(-30,-76),Vector2(12,168)))
		for i in 5:
			var tick=loc+Vector2(-13,i*42-76)
			draw_line(tick,tick+Vector2(6,0),Color(INK,.7))
			text(tick+Vector2(26,0),str(40-7*i)+"°",17,INK,Ink.INDEX)
	var note=message
	if note.is_empty() and calibrating:
		note="校准热成像"+"·".repeat(1+int(Time.get_ticks_msec()/260)%3)
	if not note.is_empty():
		var w=Ink.BODY.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var at=Vector2(mid.x,size.y-190)
		panel(at,Vector2(w+62,48),Color(NIGHT,.91),23)
		draw_circle(at-Vector2(w*.5+12,0),4,Ink.RED if problem and not message.is_empty() else GOLD,true,-1,true)
		text(at+Vector2(8,0),note,18)
