extends Control
## Two sides of the case by the door. The portrait index never discloses
## the day's exception; a familiar face is not an answer to the intercom.
const Registry=preload("res://scripts/registry_skin.gd")
const SceneKey=preload("res://scripts/field_key.gd")
const Portrait=preload("res://scripts/campaign/person_portrait.gd")
const Desk=preload("res://scripts/campaign/operator_controls.gd")
const Tape=preload("res://scripts/campaign/inner_door_tape.gd")
const STOCK=preload("res://assets/fieldwork/waybill.png")
const PAINT=preload("res://assets/fieldwork/hammertone.png")
const TOOLS=preload("res://assets/fieldwork/everyday.png")
const FOOD=preload("res://assets/fieldwork/provisions.png")
const TABS=["上午","19:00","两 声","16:00","18:00","清晨"]
const TAGS=["代 收","夜 班","敲 门","送 货","接 人","报 时"]
const ATLAS=[-1,7,2,8,-1,5]
const BASE=Color("161918")
const WARM=Color("f7c28a")
const MILK=Color("f9eed3")
const GREEN=Color("205445")
const BLACK=Color("2b2923")
const RED=Color("953222")
const SHEET=Rect2(360,86,800,450)
var resident=0
var residents=[]
var keys=[]
var video
var skip_hold
var album=""
var shown=false
var cassette
var transport={}
var card: Control
var portrait: SubViewportContainer
var sound
var reduce_motion=false

func install(c):
	album=preload("res://scripts/campaign/phone_camera.gd").album_path(c.public)
	sound=c.game.sound
	reduce_motion=not c.game.head_bob or not c.game.horror_fx
	residents=c.State.RESIDENTS
	name="ResidentRegister"
	custom_minimum_size=Vector2(1188,630)
	size_flags_horizontal=SIZE_SHRINK_CENTER
	mouse_filter=MOUSE_FILTER_IGNORE
	var body=StyleBoxFlat.new()
	body.bg_color=Color("252e2c"); body.border_color=Color("4c5752")
	body.set_border_width_all(2); body.set_corner_radius_all(15)
	body.shadow_size=24; body.shadow_color=Color("070607bf")
	c.panel.add_theme_stylebox_override("panel",body)
	c.panel.theme=Registry.THEME
	c.panel.size=Vector2(1256,686)
	c.panel.position=((c.panel.get_parent().size-c.panel.size)*.5).round()
	c.panel_body.add_child(self)
	skip_hold=preload("res://scripts/media_skip.gd").mount(self,c.game,skip_tape,play,Vector2(54,126))
	for i in residents.size():
		var place=Vector2(24+(i%2)*154,86+(i/2)*153)
		var b=hotspot("Resident"+str(i+1),Rect2(place,Vector2(143,144)),residents[i][0]+"。"+residents[i][1],select.bind(i))
		keys.append(b)
		var still=Portrait.add(b,Portrait.Cast.SKINS[i],98)
		still.position=Vector2(22,8); still.size=Vector2(98,98)
		still.mouse_filter=MOUSE_FILTER_IGNORE
		still.modulate=Color("fce9cd")
	cassette=hotspot("DoorTape",Rect2(24,554,297,61),"V　101 留存录像",flip)
	var close=key("Esc","合上",Vector2(1050,4),c.close_panel)
	close.name="ItemIntroDismiss"
	card=Control.new()
	card.name="Card"
	card.size=SHEET.size; card.position=SHEET.position
	card.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(card)
	card.draw.connect(illustrate)
	transport[KEY_LEFT]=key("←","上一段",Vector2(357,556),go.bind(-1))
	transport[KEY_SPACE]=key("Space","播放",Vector2(558,556),play)
	transport[KEY_RIGHT]=key("→","下一段",Vector2(770,556),go.bind(1))
	transport[KEY_R]=key("R","重播",Vector2(1023,556),rewind)
	select(0,false)

func key(legend: String,title: String,at: Vector2,callback: Callable):
	var b=SceneKey.new()
	add_child(b); b.position=at
	b.configure(legend,title,callback,WARM)
	return b

func hotspot(id: String,rect: Rect2,description: String,callback: Callable):
	var hit=Button.new()
	Desk.clear(hit)
	hit.name=id
	hit.position=rect.position; hit.size=rect.size
	hit.accessibility_name=description
	hit.pressed.connect(callback)
	for action in [hit.mouse_entered,hit.mouse_exited,hit.focus_entered,hit.focus_exited]:
		action.connect(queue_redraw)
	add_child(hit)
	return hit

func select(index: int,click=true):
	skip_hold.reset()
	shown=false
	if video:
		video.hide(); video.seek(0.,false)
	card.show()
	# Use the actual fitted head in the large photo. The index only has
	# enough pixels for a thumbnail. Hold one pose for the exposed card.
	if index!=resident or not is_instance_valid(portrait):
		if is_instance_valid(portrait):
			card.remove_child(portrait)
			portrait.queue_free()
		resident=index
		portrait=Portrait.photograph(card,Portrait.Cast.SKINS[index],237)
		portrait.name="Photograph"; portrait.size=Vector2(237,237)
		portrait.position=Vector2(68,44)
		portrait.rotation=-.047; portrait.modulate=Color("fff2db")
		var negative=portrait.get_child(0)
		negative.get_child(0).animation.pause()
		var camera=negative.get_camera_3d()
		if camera:
			camera.environment.background_color=Color("55726a")
			camera.fov=31.
	card.accessibility_name=keys[index].accessibility_name
	card.queue_redraw()
	refresh()
	if click:
		sound.ui("move")
		keys[index].grab_focus()

func flip():
	if shown:
		select(resident)
		return
	shown=true
	if not video:
		video=Tape.new()
		video.mount(self,reduce_motion)
		# Only turning the actual case over files its tape on this handset.
		DirAccess.make_dir_recursive_absolute(album)
		var receipt=FileAccess.open(album.path_join("door101.seen"),FileAccess.WRITE)
		if receipt: receipt.close()
		video.position=SHEET.position
		video.transport_changed.connect(refresh)
		hotspot("PausePicture",SHEET,"播放或暂停录像",play)
	card.hide()
	video.show()
	video.seek(0.,true)
	skip_hold.hint()
	cassette.grab_focus()
	refresh()

func refresh():
	for code in transport: transport[code].visible=shown
	var hit=get_node_or_null("PausePicture")
	if hit: hit.visible=shown
	if shown:
		if video.cursor>=video.RUN: skip_hold.reset()
		transport[KEY_SPACE].rename_verb("暂停" if video.playing else "重播" if video.cursor>=video.RUN else "继续")
		cassette.accessibility_name="V　回到通讯录"
	else: cassette.accessibility_name="V　101 留存录像"
	queue_redraw()

func go(direction: int):
	skip_hold.reset()
	if shown: video.change(direction)

func skip_tape():
	if shown: video.seek(video.RUN,false)

func play():
	skip_hold.reset()
	if shown: video.toggle()

func rewind():
	skip_hold.reset()
	if shown: video.seek(0.,true)

func key_input(event: InputEvent) -> bool:
	if shown and video.cursor<video.RUN and skip_hold.handle(event): return true
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_V:
		if not event.echo: flip()
	elif code>=KEY_1 and code<=KEY_6:
		if not event.echo: select(code-KEY_1)
	elif shown and transport.has(code):
		if not event.echo: transport[code].pressed.emit()
	elif not shown and code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var step={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-2,KEY_DOWN:2}
		select(posmod(resident+step[code],residents.size()))
	else: return false
	return true

static func stamp(surface: Control,at: Vector2,words: String,px: int,color: Color,digit=false):
	surface.draw_string(Registry.INDEX if digit else Registry.BODY,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	draw_texture_rect(PAINT,Rect2(-14,-8,1216,646),false,Color(.43,.52,.47,.88))
	draw_line(Vector2(341,8),Vector2(341,617),BASE,3.)
	for y in [19,611]:
		draw_circle(Vector2(342,y),6,Color("91887a"))
		draw_line(Vector2(338,y+2),Vector2(346,y-2),BASE,2.)
	stamp(self,Vector2(26,44),"槐荫里",28,MILK)
	stamp(self,Vector2(148,44),"住户通讯录",22,WARM)
	for i in keys.size():
		var b=keys[i]
		var chosen=not shown and i==resident
		var hot=b.is_hovered() or b.has_focus()
		var rect=b.get_rect()
		var corner=rect.position
		draw_rect(rect.grow(2),WARM if chosen or hot else BASE)
		draw_rect(rect,WARM if chosen else Color("242925"))
		var color=BASE if chosen else MILK
		stamp(self,corner+Vector2(7,24),str(i+1),17,color,true)
		stamp(self,corner+Vector2(24,132),residents[i][0].get_slice(" · ",0),20,color)
		if chosen:
			var tip=corner+Vector2(132,122)
			draw_colored_polygon([tip,tip+Vector2(-10,-6),tip+Vector2(-10,6)],RED)
	draw_rect(SHEET.grow(7),BASE)
	draw_rect(SHEET.grow(8),Color("676959"),false,2.)
	stamp(self,Vector2(362,42),"101　/　住户留存录像" if shown else "值班室　/　来访底册",24,MILK)
	if not shown:
		stamp(self,Vector2(378,593),"1 – 6",22,WARM,true)
		stamp(self,Vector2(445,593),"选住户",19,MILK)
		stamp(self,Vector2(757,593),"认得脸，也要用存过的号码回拨。",19,Desk.MINT)
	var face=cassette.get_rect()
	var hot=cassette.has_focus() or cassette.is_hovered()
	draw_rect(face,Color("0b1a19"))
	draw_rect(face,WARM if hot or shown else Color("838574"),false,1.7)
	draw_texture_rect(Desk.crop(0),Rect2(26,556,70,57),false)
	draw_rect(Rect2(111,569,30,30),WARM)
	stamp(self,Vector2(120,591),"V",17,BASE)
	stamp(self,Vector2(153,592),"返回通讯录" if shown else "101 门外录像",21,WARM if hot else MILK)

func illustrate():
	var entry=residents[resident]
	var line=entry[0].split(" · ")
	var habits=entry[1].trim_suffix("。").split("；" if "；" in entry[1] else "，",false,1)
	card.draw_texture_rect(STOCK,Rect2(0,0,800,450),false)
	card.draw_rect(Rect2(58,36,263,284),Color("251e1d68"))
	card.draw_set_transform(Vector2(56,33),-.047)
	card.draw_rect(Rect2(0,0,261,279),MILK)
	card.draw_rect(Rect2(10,10,241,241),BLACK)
	stamp(card,Vector2(14,271),"HY    0%d    /    06"%[resident+1],15,BLACK,true)
	card.draw_set_transform(Vector2.ZERO)
	stamp(card,Vector2(362,92),line[0],44,BLACK)
	card.draw_rect(Rect2(613,48,133,54),GREEN,false,3)
	card.draw_string(Registry.BODY,Vector2(613,86),line[1],HORIZONTAL_ALIGNMENT_CENTER,133,28,GREEN)
	var slot=Rect2(359,172,211,58)
	card.draw_rect(slot,Color("d4c3a8"))
	card.draw_rect(Rect2(359,172,77,58),GREEN)
	stamp(card,Vector2(372,209),TAGS[resident],21,MILK)
	stamp(card,Vector2(452,212),TABS[resident],29,RED,resident in [1,3,4])
	stamp(card,Vector2(360,282),habits[0],24,BLACK)
	card.draw_line(Vector2(360,295),Vector2(742,295),Color("786d5566"),1.4)
	stamp(card,Vector2(360,324),habits[1],21,GREEN)
	card.draw_set_transform(Vector2(670,198),.135)
	if resident==4: red_string()
	elif resident==0:
		card.draw_rect(Rect2(-64,-39,128,78),Color("785333"))
		card.draw_rect(Rect2(-62,-37,124,74),Color("b58e55"))
		card.draw_rect(Rect2(-12,-37,24,74),Color("81613c"))
		card.draw_texture_rect(STOCK,Rect2(-49,-29,73,48),false)
		stamp(card,Vector2(-41,9),"103",18,RED,true)
	else:
		var atlas=FOOD if resident==3 else TOOLS
		var n=ATLAS[resident]
		var cell=atlas.get_size()/3.
		card.draw_texture_rect_region(atlas,Rect2(-63,-63,126,126),Rect2(Vector2(n%3,n/3)*cell,cell).grow(-2))
	card.draw_set_transform(Vector2.ZERO)

func red_string():
	for i in 2:
		var tag=Vector2(5,0).rotated(i*.4)
		var rod=Vector2.DOWN.rotated(-.7+i*.88)
		var along=rod.orthogonal()
		card.draw_circle(tag,17,Color("70462a"),false,9.,true)
		card.draw_line(tag+rod*12.,tag+rod*61.,Color("70462a"),13.,true)
		for k in 3:
			var tooth=tag+rod*(40.+9.*k)
			card.draw_line(tooth,tooth+along*(11.+(k%2)*4.),Color("70462a"),6.,true)
		card.draw_line(tag+rod*17.,tag+rod*59.,Color("d4954e"),4.,true)
	card.draw_arc(Vector2(0,-34),22,0,TAU,36,RED,7.,true)
	card.draw_line(Vector2(1,-13),Vector2(-32,-48),RED,7.,true)
	card.draw_line(Vector2(1,-13),Vector2(-50,-17),RED,7.,true)
