extends Control
## Inputs are local. Only an actual patch at the receiver lights a shared lamp.
const Tape=preload("res://scripts/campaign/night_line.gd")
const Audio=preload("res://scripts/campaign/night_recordings.gd")
const Art=preload("res://scripts/campaign/last_bell_art.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Face=preload("res://scripts/campaign/operator_controls.gd")
const WHITE=Color("fff1d5")
const BLUE=Color("b2d8ff")
const HONEY=Color("ffc576")
const ROUGE=Color("ff8864")
const TRACKS=[Vector2(791,297),Vector2(791,447)]
const LEVER=Vector2(1179,579)
const LID=Rect2(102,176,559,355)
const BRANCHES=["parcel","waybill","canvas","visit","carrier"]
const TAGS=["张阿姨","快递站","护士站","社区回拨","正式频道"]
var radio
var f: Dictionary
var earned=[]
var routes={}
var roll=4
var track=-1
var contact=-1
var quiet=false
var player=AudioStreamPlayer.new()
var turn=0.
var age=0.
var pull=0.
var missed=0.
var pending=0.
var chasing=false
var hand=Vector2.ZERO
var backdrop: Texture2D
var shell: Texture2D
var metal: Texture2D
var images=[]
var hovering=-1

func build(owner):
	radio=owner
	backdrop=load("res://assets/last_bell/porcelain.png")
	shell=load(Art.SHELL)
	metal=load("res://assets/last_bell/terminal.png")
	for i in 5: images.append(Face.crop(i))
	player.bus="Voice"; add_child(player)
	mouse_filter=MOUSE_FILTER_STOP
	accessibility_name="夏禾的五号带。左右换路，数字 1、2 试听，E 接线。"
	visibility_changed.connect(stop_when_hidden)
	resized.connect(queue_redraw)
	f=owner.c.public.five_day
	routes=Tape.routing(f)
	earned=Tape.leads(owner.c.public)
	if lit(roll): skip_lit()
	refresh(owner.c.public)
	click(.89)

func stop_when_hidden():
	if not is_visible_in_tree():
		player.stop(); chasing=false

func click(pitch: float):
	radio.c.game.sound.effect("recorder_arm",-18,pitch)

func lit(n: int) -> bool:
	var key=BRANCHES[n]
	return routes.get(key,"")==Tape.channel(f,key)

func skip_lit():
	if not lit(4):
		roll=4; return
	for i in 4:
		if BRANCHES[i] in earned and not lit(i):
			roll=i; return

func refresh(view: Dictionary):
	f=view.five_day
	earned=Tape.leads(view)
	var latest=Tape.routing(f)
	if routes!=latest:
		routes=latest
		pending=0.
		if lit(roll):
			click(1.17)
			contact=roll; pull=.65
			player.stop(); chasing=false; track=-1; missed=0.
	if not quiet and Tape.rescued(f):
		quiet=true; player.stop(); chasing=false; turn=0.; age=0.
		radio.c.game.sound.spatial("locker_tap",radio.c.targets.pipe.global_position,-11)
		if f.event=="D5-05":
			player.stream=Audio.sample(f,"carrier",Tape.channel(f,"carrier"),true)
			if player.stream: player.play()
	queue_redraw()

func choose(n: int):
	if quiet or n<0 or n>=5 or BRANCHES[n] not in earned or pending>0: return
	roll=n; track=-1; missed=0.; pull=0.; chasing=false
	player.stop(); click(.85+.054*n)

func step(direction: int):
	for i in range(1,6):
		var n=posmod(roll+i*direction,5)
		if BRANCHES[n] in earned:
			choose(n); return

func listen(n: int):
	if quiet or pending>0 or lit(roll): return
	player.stop(); click(.99+n*.07)
	track=n; missed=0.
	player.stream=Audio.sample(f,BRANCHES[roll],"AB"[n])
	if player.stream: player.play()

func plug():
	if quiet or track<0 or pending>0 or lit(roll): return
	player.stop(); click(.74)
	var key=BRANCHES[roll]
	var line="AB"[track]
	if Tape.channel(f,key)!=line:
		missed=1.85; track=-1
		radio.c.game.sound.effect("click",-13,.69)
		return
	pending=1.8
	radio.c.request("five_refuge_radio","link",key+":"+line)

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_LEFT,KEY_RIGHT,KEY_1,KEY_2,KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: return false
	if event.echo: return true
	match code:
		KEY_LEFT: step(-1)
		KEY_RIGHT: step(1)
		KEY_1: listen(0)
		KEY_2: listen(1)
		_:
			if quiet: radio.c.close_panel()
			elif lit(roll): skip_lit()
			else: plug()
	return true

func return_to_receiver():
	if f.event=="D5-05": radio.open("correction" if f.correction_published else "radio")
	else: radio.c.close_panel()

func port(n: int) -> Vector2:
	return Vector2(263+222*n,710+absf(n-2)*10)

func pick(p: Vector2) -> int:
	if Rect2(1198,47,211,83).has_point(p): return 9
	if Rect2(68,46,274,83).has_point(p): return 8
	if quiet: return -1
	for i in 5:
		if BRANCHES[i] in earned and p.distance_to(port(i))<86.: return i
	if not lit(roll):
		for i in 2:
			if Rect2(TRACKS[i]-Vector2(72,66),Vector2(622,128)).has_point(p): return 5+i
	if p.distance_to(LEVER)<65.: return 7
	return -1

func _gui_input(event: InputEvent):
	if not event is InputEventMouse: return
	hand=event.position
	hovering=pick(hand)
	mouse_default_cursor_shape=CURSOR_DRAG if chasing else CURSOR_POINTING_HAND if hovering>=0 else CURSOR_ARROW
	queue_redraw()
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	accept_event()
	if event.pressed:
		match hovering:
			8: return_to_receiver()
			9: radio.c.close_panel()
			7:
				if lit(roll): skip_lit()
				elif track>=0: plug()
				else: chasing=true
			5,6: listen(hovering-5)
			_: choose(hovering)
	elif chasing:
		chasing=false
		if hovering in [5,6]:
			listen(hovering-5); plug()

func _process(delta: float):
	if not is_visible_in_tree() or radio==null: return
	var held=radio.playback_held()
	player.stream_paused=held
	if held: return
	age+=delta
	if not quiet: turn+=delta*(3.4 if player.playing else .71)
	pending=maxf(0.,pending-delta)
	missed=maxf(0.,missed-delta)
	if pull>0:
		pull=maxf(0.,pull-delta)
		if pull==0 and not quiet and contact==roll: skip_lit()
	if not quiet or age<5.: queue_redraw()

func note(at: Vector2,text: String,px: int,tone: Color,face: Font=Ink.BODY,center=false):
	if center: at.x-=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string_outline(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("030816c0"))
	draw_string(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func source_line() -> String:
	match roll:
		0: return "“先放你家，别放 101 门口。”"
		1: return "灰纸箱　／　尾号 "+str(f.codes.order)
		2: return "“只收干净帆布。”"
		3: return "只听清了开头，电话就断了。"
		_: return str(f.codes.frequency)+"　／　车站尚未开放" if radio.c.public.evidence.has("five_correction") else str(f.codes.frequency)+"　／　待命"

func cable(end: Vector2):
	var pts=PackedVector2Array()
	var base=Vector2(352,493)
	for i in 67:
		var u=i/66.
		pts.append(base.bezier_interpolate(Vector2(336,677),Vector2(674,459+minf(end.y,519.)*.31),end,u))
	draw_polyline(pts,Color("100c1bdd"),16.,true)
	draw_polyline(pts,Color("8e211c"),10.,true)
	draw_polyline(pts,Color("dc3b20"),6.,true)
	for i in range(1,66,2):
		draw_line(pts[i]-Vector2(1,2),pts[i+1]-Vector2(1,2),Color("f8975b"),1.8,true)

func socket(at: Vector2,r: float,on: bool,hot: bool):
	var extent=Vector2.ONE*r
	if hot: draw_arc(at,r+5.,-.5,TAU-.9,48,HONEY,3.,true)
	draw_texture_rect(metal,Rect2(at-extent,extent*2),false)
	if on:
		draw_circle(at,r*.62,Color(HONEY,.12),true,-1,true)
		draw_circle(at,r*.3,Color("d5621c"),true,-1,true)
		draw_circle(at,r*.23,HONEY,true,-1,true)
		draw_circle(at-Vector2(2.,2.),r*.13,WHITE,true,-1,true)

func _draw():
	if radio==null or not shell or f.is_empty(): return
	draw_texture_rect(backdrop,Rect2(0,-30,1440,960),false,Color(.72,.72,.85))
	note(Vector2(95,99),("回到电台" if f.event=="D5-05" else "放下"),21,HONEY if hovering==8 else WHITE)
	note(Vector2(1300,99),Pad.label("Esc")+"    离开",21,HONEY if hovering==9 else WHITE,Ink.BODY,true)
	note(Vector2(720,100),"07　／　备用绕组",35,WHITE,Art.Serif,true)
	Art.cassette(self,shell,LID,turn)
	if quiet:
		note(Vector2(1007,261),"夏禾",34,HONEY,Art.Serif,true)
		var answer="我够得着下层的制动杆。" if f.event=="D5-05" else "别撬盖板。检修道能走。"
		note(Vector2(1007,333),answer,29,WHITE,Art.Serif,true)
		if age>1.4: note(Vector2(1007,399),"到接待处，替我把名字划掉。",29,WHITE,Art.Serif,true)
		if age>2.5: note(Vector2(1007,468),"工 04",24,ROUGE,Ink.BODY,true)
		cable(LEVER)
	else:
		var key=BRANCHES[roll]
		note(Vector2(764,196),TAGS[roll]+"　·　"+source_line(),22,HONEY)
		if lit(roll):
			note(Vector2(996,347),"这一路已经亮了。",30,WHITE,Art.Serif,true)
			note(Vector2(996,412),"换一张照片",20,BLUE,Ink.BODY,true)
		else:
			for i in 2:
				var at=TRACKS[i]
				var selected=track==i
				socket(at,53,selected,hovering==5+i)
				note(at+Vector2(77,-17),"AB"[i]+"   ／   "+("" if Pad.active else str(i+1)+"  ")+"试听",18,HONEY if selected else BLUE)
				var sentence=Tape.clip(f,key,"AB"[i])
				draw_multiline_string_outline(Ink.BODY,at+Vector2(77,22),sentence,HORIZONTAL_ALIGNMENT_LEFT,458,22,3,4,Color("071029"))
				draw_multiline_string(Ink.BODY,at+Vector2(77,22),sentence,HORIZONTAL_ALIGNMENT_LEFT,458,22,3,WHITE)
				if selected and player.playing:
					var pct=clampf(player.get_playback_position()/maxf(.01,player.stream.get_length()),0.,1.)
					draw_arc(at,61.,-.5*PI,TAU*pct-.5*PI,48,WHITE,2.6,true)
		var end=hand if chasing else TRACKS[track] if track>=0 else LEVER
		if missed>1.35: end+=Vector2(9*sin(missed*70),3)*((missed-1.35)*2.)
		cable(end)
		var caption="选 A 或 B，再按 E 接线" if track<0 else "E　插紧"
		if Pad.active: caption="从右边拖线到 A 或 B" if track<0 else "按右侧插头"
		if missed>0: caption="回音。换另一头。"
		if pending>0: caption="等回声…"
		if lit(roll): caption="换一路"
		note(Vector2(972,570),caption,21,ROUGE if missed>0 else WHITE,Ink.BODY,true)
		if chasing: socket(hand,31,false,true)
	socket(LEVER,48,track>=0 or quiet or pull>0,hovering==7)
	for i in 5:
		var p=port(i)
		var available=BRANCHES[i] in earned
		var picked=i==roll and not quiet
		var active=lit(i)
		var tint=HONEY if active else WHITE if available else Color("8795ba")
		draw_set_transform(p,[-.06,.075,-.022,.032,-.05][i])
		draw_texture_rect(images[i],Rect2(-71,-57,108,108),false,Color.WHITE if available else Color(.37,.4,.53))
		draw_set_transform(Vector2.ZERO)
		socket(p+Vector2(44,0),36.,active,picked or hovering==i)
		note(p+Vector2(1,88),"0"+str(i+1)+"　"+(TAGS[i] if available else "缺原件"),21,tint,Ink.BODY,true)
		if picked: draw_line(p+Vector2(-64,103),p+Vector2(56,99),ROUGE,3.,true)
	var instruction="←　→　换路　　亮起 05 和另外两路" if not Pad.active else "按照片换路　　亮起 05 和另外两路"
	if quiet: instruction="下层接通"
	note(Vector2(720,876),instruction,20,HONEY if quiet else BLUE,Ink.BODY,true)
