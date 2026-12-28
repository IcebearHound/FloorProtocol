extends Control
## Diegetic copies frame the speaker. No green/red correctness oracle:
## compare the UV stamp with the shift rule and the two appointments.
const INK=Color("2e3532")
const FADE=Color("5e655b")
const RED=Color("913d31")
const PAPER=Color("ded6bd")
const UV=Color("b7eaff")
const MILK=Color("f3ecd8")
const NUM=preload("res://assets/fonts/Oswald-Variable.ttf")
var g
var last=[]
var begun=0
var printed=0

func _ready():
	position=Vector2.ZERO
	size=Vector2(1440,900)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(false)
	shade=GradientTexture2D.new()
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.47); shade.fill_to=Vector2(.92,.47)
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.32,.67,1.])
	shade.gradient.colors=PackedColorArray([Color("08090800"),Color("0809080a"),Color("080908d7"),Color("080908da")])

var picker
var lamp: OmniLight3D
var old_box: Vector2
var contacts={}
var carbon={}
var shade: GradientTexture2D
var lit_at=-1
var drawn_at=-1

func mount():
	picker=g.reception.textbox.choices
	picker.optic=self
	picker.scroll.hide()
	var box=picker.dialogue
	old_box=Vector2(box.position.x,box.size.x)
	box.position.x=44; box.size.x=875
	box.stage_replies(155.)
	var lens=g.reception.camera
	var eyes=g.world.reception_npc.global_position+Vector3.UP*1.55
	var distance=lens.global_position.distance_to(eyes)
	lens.fov=clampf(rad_to_deg(2.*atan(.89/maxf(distance,.1))),20.,58.)
	lamp=OmniLight3D.new()
	lamp.light_specular=.16
	lamp.omni_range=1.9
	lamp.shadow_enabled=false
	lens.add_child(lamp)
	lamp.position=Vector3(-.49,.35,.81-distance)

func leave(answered=false):
	carbon.clear()
	if not is_instance_valid(picker):
		hide(); set_process(false)
		return
	# Only the authoritative turn can print a stub. Walking away or
	# losing focus leaves both documents exactly as they were.
	var s=g.state
	if answered and s.has("double_entry") and not last.is_empty() and s.visitor_serial==last[0]+1:
		var print_ink="作废"
		if s.visitor_index>last[3]:
			print_ink=s.double_entry.first if not last[3] else "已拒绝" if s.double_entry.first=="已放行" else "已放行"
		carbon={"time":Time.get_ticks_msec(),"mark":print_ink,"number":last[4],"index":last[3]}
		g.sound.effect("switch",-11.,.70)
	picker.optic=null
	picker.scroll.show()
	var box=picker.dialogue
	box.stage_replies(0.)
	box.position.x=old_box.x; box.size.x=old_box.y
	picker=null; lamp=null; contacts.clear()
	visible=not carbon.is_empty(); set_process(visible); queue_redraw()
	last=[]; drawn_at=-1; lit_at=-1

func display(game):
	g=game
	var s=g.state
	carbon.clear()
	var snap=[s.visitor_serial,s.visitor_checked,s.visitor_crosschecked,s.visitor_index,s.visitor_number]
	if last==snap and visible: return
	var now=Time.get_ticks_msec()
	if not is_instance_valid(picker):
		mount(); begun=now
	if s.visitor_checked and lit_at<0: lit_at=now
	if s.visitor_crosschecked and drawn_at<0: drawn_at=now
	printed=now
	last=snap
	show(); set_process(true); queue_redraw()

func _process(_delta):
	var now=Time.get_ticks_msec()
	if not carbon.is_empty():
		if now-carbon.time>=700 or g.phase!="playing" or g.ui_block or not g.reception.overlay.visible:
			carbon.clear(); hide(); set_process(false)
		queue_redraw()
		return
	if not is_instance_valid(lamp): return
	var uv=0. if lit_at<0 else 1.-smoothstep(90.,650.,now-lit_at)
	lamp.light_color=Color("ffd8aa").lerp(Color("756bff"),uv)
	lamp.light_energy=.43+.48*uv
	if now-printed>720: set_process(false)
	queue_redraw()

# Hit-test by verb, not by the previous row number. Pulling the paper
# first must never turn a second click on that paper into a verdict.
func input(event: InputEvent) -> bool:
	if not event is InputEventMouseMotion and not event is InputEventMouseButton: return false
	var at=get_global_transform_with_canvas().affine_inverse()*event.position
	for i in picker.rows.size():
		var id=picker.rows[i].id
		if not contacts.has(id) or not contacts[id].has_point(at): continue
		if event is InputEventMouseMotion:
			if id!="__end": picker.select(i)
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			picker.select(i); picker.accept()
		return true
	return true

func active(id: String) -> bool:
	return picker.selected>=0 and picker.selected<picker.rows.size() and picker.rows[picker.selected].id==id

func verb(id: String,rect: Rect2):
	for i in picker.rows.size():
		if picker.rows[i].id!=id: continue
		var hot=active(id)
		var key="Esc" if id=="__end" else str(i+1)
		var caption="离开" if id=="__end" else picker.rows[i].text
		var color=Color("ffc57f") if hot else MILK
		var w=43. if id=="__end" else 32.
		var x=rect.get_center().x-(w+11.+g.hud.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)*.5
		var y=rect.get_center().y
		draw_rect(rect,Color("141919ed") if hot else Color("0a1010da"))
		if hot: box(rect.position.x,rect.position.y,rect.size.x,2,color)
		draw_rect(Rect2(x,y-15,w,31),color,hot)
		word(Vector2(x,y+7),key,18,INK if hot else MILK,w)
		word(Vector2(x+w+11,y+8),caption,22,color)
		contacts[id]=rect
		return

func seal(id: String,x: float,ink: Color):
	var hot=active(id)
	# Stay below the pull tab's hit area, even when the same hand
	# double-clicks as the second check completes.
	var y=654. if hot else 662.
	draw_set_transform(Vector2(x,y),-.03 if id=="admit" else .03)
	# Lacquered mushroom handle, ferrule and ink pad.
	box(-59,-6,123,15,Color("050809bb"))
	box(-59,-22,118,18,Color("161917"))
	box(-55,-25,110,11,ink.darkened(.35))
	box(-54,-28,108,9,ink)
	box(-17,-51,34,25,ink.darkened(.35))
	box(-11,-51,10,23,ink)
	box(-21,-34,42,6,Color("c09a5e"))
	draw_circle(Vector2(0,-61),30,ink.darkened(.37),true,-1.,true)
	for i in 12:
		var t=i/12.
		draw_circle(Vector2(-2.-8.*t,-63.-11.*t),28.-22.*t,ink.darkened(.28).lerp(ink.lightened(.16),t),true,-1.,true)
	draw_arc(Vector2(-6,-68),15.,PI*1.15,PI*1.45,14,Color("fff1cd99"),3.,true)
	box(-50,-22,99,2,Color("ffffff27"))
	box(-53,-11,106,2,Color("000000aa"))
	draw_arc(Vector2(0,-61),31,PI*1.07,PI*1.8,26,Color("ffd695") if hot else Color("f6dbac87"),2.,true)
	draw_set_transform(Vector2.ZERO)
	verb(id,Rect2(x-87,676,174,54))
	contacts[id]=Rect2(x-87,559,174,171)

func controls(s,shift: float):
	draw_set_transform(Vector2.ZERO)
	contacts.clear()
	if not s.visitor_checked:
		verb("check",Rect2(190,489+shift,180,53))
		contacts.check=Rect2(94,148+shift,376,397)
	if not s.visitor_crosschecked:
		verb("record",Rect2(1068,499+shift,192,53))
		contacts.record=Rect2(974,160+shift,376,397)
	if s.visitor_checked and s.visitor_crosschecked:
		seal("admit",1067.,Color("317869"))
		seal("reject",1260.,Color("b6533b"))
	verb("talk",Rect2(605,597,230,54))
	verb("__end",Rect2(1229,807,152,49))

func word(at: Vector2,string: String,pt: int,color: Color,width: float=0.,numbers: bool=false):
	draw_string(NUM if numbers else g.hud.font,at,string,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width if width>0 else -1,pt,color)

func box(x: float,y: float,w: float,h: float,tint: Color):
	draw_rect(Rect2(x,y,w,h),tint)

func impression():
	var elapsed=Time.get_ticks_msec()-carbon.time
	var slide=456.*smoothstep(430.,700.,elapsed)
	draw_set_transform(Vector2(999+slide,177),.035)
	box(6,10,345,147,Color("00000099"))
	box(0,0,345,147,PAPER)
	for i in 22: draw_circle(Vector2(14+15*i,146),3.,Color("5b4e3e"))
	word(Vector2(23,42),"存根联   /   0"+str(1+carbon.index),21,INK)
	box(22,56,301,1,Color("a99e83"))
	word(Vector2(23,117),"%03d"%carbon.number,45,INK,0,true)
	var size_ink=1.+.6*(1.-smoothstep(0.,108.,elapsed))
	var ink=Color("23605a") if carbon.mark=="已放行" else RED
	draw_set_transform(Vector2(1225+slide,271),-.156,Vector2.ONE*size_ink)
	draw_rect(Rect2(-85,-37,170,74),ink,false,4.)
	draw_rect(Rect2(-78,-30,156,60),ink,false,1.)
	word(Vector2(-75,14),carbon.mark,36,ink,150)

func _draw():
	if not carbon.is_empty():
		impression()
		return
	if not is_instance_valid(g) or not is_instance_valid(picker) or not g.state.has("double_entry"): return
	# Feather out above the caption. The visitor, not the dialogue
	# or the keys, is under the desk lamp.
	var field=preload("res://scripts/field_frame.gd").screen(self)
	draw_texture_rect_region(shade,Rect2(field.position,Vector2(field.size.x,450.-field.position.y)),Rect2(0,0,shade.width,shade.height*.5))
	var clear=Color(1,1,1,0)
	draw_polygon(PackedVector2Array([Vector2(field.position.x,450),Vector2(field.end.x,450),Vector2(field.end.x,701),Vector2(field.position.x,701)]),
		PackedColorArray([Color.WHITE,Color.WHITE,clear,clear]),
		PackedVector2Array([Vector2(0,.5),Vector2(1,.5),Vector2(1,.78),Vector2(0,.78)]),shade)
	var s=g.state
	var z=clampf((Time.get_ticks_msec()-begun)/280.,0,1)
	var copy=clampf((Time.get_ticks_msec()-drawn_at)/400.,0,1)
	var scan=clampf((Time.get_ticks_msec()-lit_at)/430.,0,1)
	var shift=42.*pow(1.-z,3)
	draw_set_transform(Vector2(103,171+shift),-.043)
	for x in [148,180]: box(x,-255+field.position.y,16,265-field.position.y,Color("153136"))
	box(7,11,345,300,Color("00000077"))
	box(0,3,345,300,Color("7b7967"))
	box(0,0,345,300,Color("cbc5af"))
	box(0,0,345,66,Color("254748"))
	box(144,8,57,10,Color("142524"))
	box(155,-36,35,50,Color("434d48"))
	box(158,-24,29,33,Color("b8b79d"))
	box(163,-20,19,25,Color("777867"))
	draw_circle(Vector2(172.5,-10.),5.,Color("434d48"))
	if active("check") and not s.visitor_checked:
		draw_rect(Rect2(-3,-3,351,306),Color("ffc178"),false,3.)
	word(Vector2(20,48),"来访工牌",23,MILK)
	word(Vector2(212,49),"FP   /   07",22,Color("9bc9bd"),110,true)
	word(Vector2(21,103),"预约",17,FADE)
	word(Vector2(92,104),g.director.APPOINTMENTS[s.visitor_claim],23,INK)
	box(19,124,307,97,Color("343a52") if s.visitor_checked else Color("b7b59c"))
	for i in 27:
		draw_line(Vector2(20+i*10,216),Vector2(60+i*10,129),Color("90b7ed26") if s.visitor_checked else Color("7b817332"),1)
	if s.visitor_checked:
		word(Vector2(35,166),"紫外",18,UV)
		word(Vector2(35,194),"签章",18,UV)
		var stamp="%03d"%s.visitor_number
		for i in 3:
			if scan*307.>120+i*60: word(Vector2(112+i*60,201),stamp[i],63,UV if i<2 else MILK,61,true)
		if scan<1.:
			for r in 10: box(19+scan*302.-r,124,5.+2.*r,97,Color(UV,.06))
			box(19+scan*302.,124,3,97,UV)
	else:
		for i in 3:
			var center=Vector2(115+i*58,173)
			draw_arc(center,23.,0,TAU,40,Color("89907e"),1.,true)
			draw_circle(center,6.,Color("89907e"))
		word(Vector2(39,182),"UV",21,FADE,0,true)
	for i in 70:
		var x=20+i*3
		box(x,245,2. if (i*7)%9>3 else 1.,28 if i%4 else 32,INK)
	word(Vector2(245,270),"0"+str(s.visitor_index+1)+" / 02",19,INK,82,true)
	draw_set_transform(Vector2(997,171+shift+(52.*pow(1.-copy,3) if s.visitor_crosschecked else 0.)),.035)
	box(6,9,345,295,Color("00000066"))
	box(3,-13,338,313,Color("6c5840"))
	box(6,-5,334,310,Color("b39d7d"))
	box(-2,0,344,300,Color("7a6b54"))
	box(0,0,345,295,PAPER)
	box(14,14,317,267,Color("c8c1ab"))
	box(15,15,315,265,PAPER)
	if active("record") and not s.visitor_crosschecked:
		draw_rect(Rect2(-3,-3,351,301),Color("ffc178"),false,3.)
	for i in 22: draw_circle(Vector2(14+15*i,293),3.,Color("85725a"))
	box(138,-18,69,39,Color("414238"))
	box(143,-14,59,26,Color("707766"))
	box(147,-9,51,5,Color("b6b8a5"))
	word(Vector2(25,58),"夜班预约",25,INK)
	word(Vector2(225,57),"存根联",18,RED,93)
	for i in 26: box(23+i*12,75,7,1,FADE)
	if s.visitor_crosschecked:
		word(Vector2(26,112),"登记",17,FADE)
		word(Vector2(95,113),g.director.APPOINTMENTS[s.visitor_expected],23,INK)
		box(27,135,290,1,Color("aa9e86"))
		word(Vector2(26,178),"签章尾号",18,FADE)
		word(Vector2(154,181),"仅收偶数" if s.parity==0 else "仅收奇数",25,RED,151)
		box(27,202,290,1,Color("aa9e86"))
	else:
		for y in [115,159,203]: box(26,y,291,1,Color("b8af9a"))
		box(146,79,52,92,RED)
		for y in [128,141]:
			for side in [-1,1]:
				draw_line(Vector2(172+side*13,y),Vector2(172,y+9),MILK,3.,true)
	word(Vector2(26,252),"上联" if s.visitor_index else "交档处",16,FADE)
	if s.visitor_index:
		draw_set_transform(Vector2(1163,406+shift),-.082)
		draw_rect(Rect2(0,0,137,44),RED,false,2.)
		word(Vector2(0,31),s.double_entry.first,22,RED,137)
	else: word(Vector2(125,254),"06    /    档案室",20,INK,183)
	controls(s,shift)
