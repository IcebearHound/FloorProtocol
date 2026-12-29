extends Control
## A close-up of the desk set. Reuse the room's actual telephone, not its
## collision shape, highlight or camera; only redraw its viewport on motion.
const Appearance=preload("res://scripts/registry_skin.gd")
const Supper=preload("res://scripts/campaign/opposite_setting.gd")
const BONE=Color("ece1c8")
const LIME=Color("acffcb")
const BRASS=Color("f5b76d")
const TYPE=Color("1c2330")
const DULL=Color("b9c3cf")
const WELL=Color("11171f")
const STOP=Color("ff9179")

var game
var display: SubViewport
var cradle: Node3D
var ringing=-1.
var echo=false
var beats=0
var led=false
var connecting=false

static func plate(fill: Color,radius=5,lip=Color.TRANSPARENT,depth=0) -> StyleBoxFlat:
	var box=StyleBoxFlat.new()
	box.bg_color=fill; box.set_corner_radius_all(radius)
	box.border_color=lip; box.border_width_bottom=depth
	return box

func emboss(rect: Rect2,tint: Color,curve=5):
	draw_style_box(plate(tint,curve),rect)

func stamp(text: String,x: float,y: float,px: int,tint: Color,font: Font=Appearance.BODY):
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func lamp(center: Vector2,tint: Color,on=true):
	draw_circle(center+Vector2.DOWN,9,Color("747d85"))
	draw_circle(center,9,Color("0d1016"))
	if on:
		for radius in [19,15,11]:
			draw_circle(center,radius,Color(tint,.065))
	draw_circle(center,6,tint if on else Color("485261"))
	draw_circle(center-Vector2(1.5,1.6),2,Color(1,.99,.85,.84 if on else .21))

func _draw():
	for n in range(6,0,-1):
		emboss(Rect2(-3*n,3,1096+6*n,642+4*n),Color(0,0,0,.103),23)
	emboss(Rect2(0,0,1096,642),Color("0c1017"),20)
	emboss(Rect2(0,0,1096,632),Color("84909b"),18)
	emboss(Rect2(2,3,1092,628),Color("2c3746"),17)
	emboss(Rect2(11,11,407,606),Color("435267"),13)
	# Random grain and hairline scratches are fixed to the enclosure.
	var rng=RandomNumberGenerator.new(); rng.seed=7607
	for i in 2700:
		var a=Vector2(rng.randf_range(13,1083),rng.randf_range(14,615))
		draw_line(a,a+Vector2(rng.randf_range(.4,3.1),.7),Color(BONE,rng.randf_range(.02,.10)))
	for at in [Vector2(26,27),Vector2(402,27),Vector2(26,601),Vector2(402,601),Vector2(1068,27),Vector2(1068,601)]:
		draw_circle(at,8,Color("222b38")); draw_circle(at,6,Color("969893"))
		var axis=Vector2.from_angle(rng.randf_range(-2.,1.))*5
		draw_line(at-axis,at+axis,TYPE,2,true)
	emboss(Rect2(431,15,649,603),Color("566174"),14)
	emboss(Rect2(431,13,649,602),Color("111923"),14)
	emboss(Rect2(435,19,641,594),Color("212a38"),12)
	draw_line(Vector2(462,107),Vector2(1048,107),Color("647183"))
	draw_line(Vector2(462,109),Vector2(1048,109),WELL)
	# Screen-printed factory mark and vents.
	stamp("槐  荫  里",54,71,23,BONE)
	stamp("总   机",183,71,23,Color("c9ced7"))
	for i in 14:
		var x=273+7*i
		emboss(Rect2(x,44,4,33),Color("79879b"),2)
		emboss(Rect2(x,43,4,32),Color("1d2939"),2)
	for i in range(13,0,-1):
		draw_set_transform(Vector2(216,299),-.06,Vector2(1,.47))
		draw_circle(Vector2.ZERO,102+5*i,Color(0,0,0,.061))
	draw_set_transform(Vector2.ZERO)
	emboss(Rect2(51,386,327,84),Color("8693a4"),7)
	emboss(Rect2(51,384,327,84),Color("0d1420"),7)
	emboss(Rect2(56,390,317,72),Color("112a25"),4)
	var returning=echo and ringing>.84
	var strike=returning and beats>0 and ringing-.84-Supper.STROKES[beats-1]<.16
	var tint=(BONE if strike else STOP) if returning else LIME
	stamp("13" if returning else "07",76,445,48,tint,Appearance.INDEX)
	stamp("回铃" if returning else "分机",133,435,18,tint)
	for i in 20:
		var h=3. if i%5 else 9.
		var show_signal=ringing>=0 and (returning or ringing<.62)
		if show_signal or connecting:
			h+=absf(sin(i*.43+ringing*12.))*absf(cos(i*1.4))*30.
		if returning and not strike: h*=.4
		var x=199+6*i
		draw_line(Vector2(x,426-h*.5),Vector2(x,426+h*.5),Color(tint,.83 if show_signal else .52),3)
	lamp(Vector2(340,426),tint if returning or led else BRASS,strike if returning else led or ringing>=0)
	for i in 23:
		draw_line(Vector2(57,393+3*i),Vector2(371,393+3*i),Color(0,0,0,.085))
	stamp("UDP    /    协议  %s"%game.NETWORK_PROTOCOL,54,587,14,Color("c9d5e2"))
	stamp("2 — 8   人协作",269,587,15,BONE)

func mount_set():
	var set_pieces=game.menu_stage.props.items.network
	var source=set_pieces.meshes[0]
	display=SubViewport.new(); display.size=Vector2i(760,580)
	display.transparent_bg=true; display.own_world_3d=true
	preload("res://scripts/render_quality.gd").closeup(display,Viewport.MSAA_2X)
	display.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(display)
	cradle=Node3D.new(); display.add_child(cradle)
	var phone=MeshInstance3D.new(); phone.mesh=source.mesh
	for i in phone.mesh.get_surface_count():
		phone.set_surface_override_material(i,source.get_active_material(i))
	cradle.add_child(phone)
	# The close-up is framed in the original model's unscaled coordinates.
	var keys=MeshInstance3D.new()
	keys.mesh=set_pieces.fittings.mesh
	keys.transform=source.transform.affine_inverse()*set_pieces.fittings.transform
	cradle.add_child(keys)
	var camera=Camera3D.new(); display.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=.381
	camera.look_at_from_position(Vector3(.18,.56,.5),Vector3(-.016,.06,.031))
	var studio=Environment.new()
	studio.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color=Color("c1d0d3"); studio.ambient_light_energy=.55
	camera.environment=studio
	key_light(Vector3(-.7,1,.39),Color("ffe5be"),1.55)
	key_light(Vector3(.4,.42,-1),Color("bdf8ff"),2.3)
	var image=TextureRect.new(); image.texture=display.get_texture()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.mouse_filter=MOUSE_FILTER_IGNORE
	image.position=Vector2(24,89); image.size=Vector2(380,290)
	add_child(image)

func key_light(direction: Vector3,tint: Color,energy: float):
	var key=DirectionalLight3D.new(); display.add_child(key)
	key.look_at_from_position(direction,Vector3.ZERO)
	key.light_color=tint; key.light_energy=energy

func ring(answer: bool):
	ringing=0; beats=0; echo=answer
	game.sound.handset_ring()

func tick_ring(delta: float):
	if ringing<0: return
	ringing+=delta
	if echo and beats<Supper.STROKES.size() and ringing>=.84+Supper.STROKES[beats]:
		if not game.sound.samples.has("supper_answer"):
			game.sound.samples.supper_answer=Supper.clink(863.)
		game.sound.effect("supper_answer",-14)
		beats+=1
	if ringing>=(2.58 if echo else .62): ringing=-1
	var shake=sin(ringing*104.)*.008 if ringing>=0 and ringing<.57 else 0.
	if cradle.rotation.z!=shake:
		cradle.rotation.z=shake
		display.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()
