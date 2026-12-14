extends Control
## Part of the physical handset, using the same camera image, bounds and
## polling result as the social interaction. Coordinates within PREVIEW.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const KeyCap=preload("res://scripts/field_prompt.gd")
const PREVIEW=Rect2(10,60,452,532)
const REGION=Rect2(76,116,300,300)
const MINT=Color("94e4c0")
const GOLD=Color("ffc388")
const CUES={"center":"把亮码移入框内","back":"后退一点","near":"再靠近一点","read":"保持对准"}
var phone
var preview: TextureRect
var navigation=[]
var sweep=0.
var sample={}
var held_code=""
var passes=0
var old_dim: Color

func setup(owner_phone,texture: Texture2D):
	phone=owner_phone; name="JuxinScanner"
	position=phone.device.SCREEN.position; size=phone.device.SCREEN.size
	theme=phone.c.panel.theme; mouse_filter=Control.MOUSE_FILTER_IGNORE
	old_dim=phone.backdrop.color; phone.backdrop.color=Color("0b0d11")
	preview=TextureRect.new(); preview.name="PortraitScanViewfinder"
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_SCALE
	preview.texture=texture; preview.position=PREVIEW.position; preview.size=PREVIEW.size
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE; preview.show_behind_parent=true; add_child(preview)
	var back=nav("back",phone.open.bind("juxin"),12,"返回巨信 · Esc")
	var close=nav("close",phone.c.close_panel,416,"收起手机 · Tab")
	navigation=[back,close,phone.device.island]
	for item in phone.device.get_children():
		if item is Button: navigation.append(item)

func nav(icon: String,callback: Callable,x: float,tip: String) -> Button:
	var key=phone.button("",callback,44)
	Glass.circle(key,icon)
	key.position=Vector2(x,4); key.size=Vector2(44,44); key.tooltip_text=tip
	add_child(key)
	return key

func sensor_region() -> Rect2:
	return Rect2(REGION.position/PREVIEW.size,REGION.size/PREVIEW.size)

func ui_hit(at: Vector2) -> bool:
	for button in navigation:
		if button.get_global_rect().has_point(at): return true
	return false

func read_sample(next: Dictionary) -> Dictionary:
	# A sweep across a crowd must not silently select someone's payment code.
	# Lose the lock on a changed code, a missed edge or releasing the mouse.
	sample=next
	var result=next.get("result",{})
	var code=result.get("payload","")
	if code!=held_code or code.is_empty(): passes=0
	held_code=code
	if not code.is_empty(): passes+=1
	return result if passes>=3 else {}

func dismiss():
	phone.backdrop.color=old_dim
	hide(); queue_free()

func _process(delta):
	sweep=fmod(sweep+delta*.52,1.)
	queue_redraw()

func title(at: Vector2,value: String,px: int,tone: Color):
	var font=Ink.BODY
	var w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin=at+Vector2(-w*.5,(font.get_ascent(px)-font.get_descent(px))*.5)
	draw_string(font,origin.round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func brackets(rect: Rect2,tone: Color,arm: float,width: float):
	for sign_d in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var at=rect.get_center()-sign_d*rect.size*.5
		draw_line(at,at+Vector2(sign_d.x*arm,0),tone,width,true)
		draw_line(at,at+Vector2(0,sign_d.y*arm),tone,width,true)

func _draw():
	if phone==null: return
	title(Vector2(236,27),"扫一扫",22,Glass.INK)
	var active=phone.c.game.pointer.gameplay()
	var scene=sample if active else {}
	var state=scene.get("state","")
	var ink=Glass.MUTED if not active else MINT if state in ["","read"] else GOLD
	var aperture=Rect2(PREVIEW.position+REGION.position,REGION.size)
	var tint=Color("04060896")
	var pad=REGION.position
	draw_rect(Rect2(PREVIEW.position,Vector2(PREVIEW.size.x,pad.y)),tint)
	draw_rect(Rect2(PREVIEW.position+Vector2.DOWN*REGION.end.y,Vector2(PREVIEW.size.x,pad.y)),tint)
	draw_rect(Rect2(aperture.position-Vector2.RIGHT*pad.x,Vector2(pad.x,REGION.size.y)),tint)
	draw_rect(Rect2(aperture.position+Vector2.RIGHT*REGION.size.x,Vector2(pad.x,REGION.size.y)),tint)
	brackets(aperture,ink,28.,4.)
	if active:
		var y=aperture.position.y+aperture.size.y*(.5-.48*cos(sweep*TAU))
		for i in 6:
			draw_line(Vector2(96,y+i),Vector2(376,y+i),Color(ink,.8 if i==0 else .15-.025*i),1.6,true)
	if scene.has("center"):
		var center=PREVIEW.position+scene.center*PREVIEW.size
		var half=clampf(maxf(scene.size.x*PREVIEW.size.x,scene.size.y*PREVIEW.size.y)*.55+6.,16.,136.)
		var target=Rect2(center-Vector2.ONE*half,Vector2.ONE*half*2.)
		brackets(target.intersection(PREVIEW),ink,10.,2.)
		if state=="center" and center.distance_to(aperture.get_center())>55.:
			var axis=aperture.get_center().direction_to(center)
			var tip=aperture.get_center()+axis*31.
			draw_polyline(PackedVector2Array([tip-axis.rotated(.65)*14.,tip,tip-axis.rotated(-.65)*14.]),ink,3.,true)
	if active:
		var cue=CUES.get(state,"对准同伴亮出的码" if phone.c.game.players.size()>1 else "等待同伴加入")
		var band=Vector2(236,531)
		draw_rect(Rect2(band-Vector2(112,22),Vector2(224,44)),Color("0c1215dc"))
		draw_texture_rect(Glass.glyph("share_scan"),Rect2(141,517,28,28),false,ink)
		title(band+Vector2(16,0),cue,18,ink)
		for i in 3:
			draw_rect(Rect2(204+i*23,562,18,4),ink if i<passes else Color(ink,.34))
		KeyCap.paint(self,Vector2(62,601),"WASD","移动",false)
		KeyCap.paint(self,Vector2(236,601),"F1","释放鼠标",false)
	else:
		title(Vector2(236,531),"取景已暂停",18,Glass.INK)
		KeyCap.paint(self,Vector2(236-KeyCap.width("鼠标左键","继续取景")*.5,601),"鼠标左键","继续取景")
