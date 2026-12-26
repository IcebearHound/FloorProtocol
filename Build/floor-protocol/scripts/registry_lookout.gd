extends Control
## No captured pointer, campaign state or timers. The knock, echo and
## extra reply live only as long as this particular loading curtain.
const Type=preload("res://scripts/registry_skin.gd")
const SHEET=Vector2(1440,900)
const CORNER=Vector2(1106,326)
const FRONT=Vector2(-256,-86)
const SIDE=Vector2(120,-49)
const BLACK=Color("121215")
const PAPER=Color("eadfc9")
const RED=Color("ec7254")
const START=Vector2i(3,4)
const ORIGIN=Vector2(96,317)
var cell=START
var selected=false
var elapsed=0.
var dwell=0.
var steps=0
var frame=-1
const KNUCKLE=preload("res://assets/audio/registry_rain/knuckle.ogg")
const PALM=preload("res://assets/ui/registry/rain/palm.png")
const REPLY_DELAY=.82
const EXTRA_DELAY=.68
var knock_at=Vector2i(-1,-1)
var beat=-1
var age=0.
var voices: Array[AudioStreamPlayer]=[]
var print_on_glass: TextureRect

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for pitch in [1.15,.83,.61]:
		var voice=AudioStreamPlayer.new()
		voice.bus="SFX"; voice.stream=KNUCKLE
		voice.pitch_scale=pitch; voice.volume_db=-9. if pitch==.83 else -6.
		add_child(voice); voices.append(voice)
	# The visitor leaves a print on the observer's lens, not on the room
	# behind it. Changing windows cannot shake it off.
	print_on_glass=TextureRect.new()
	print_on_glass.texture=PALM
	print_on_glass.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	print_on_glass.mouse_filter=MOUSE_FILTER_IGNORE
	var ink=CanvasItemMaterial.new(); ink.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	print_on_glass.material=ink
	add_child(print_on_glass)
	visibility_changed.connect(reset)
	reset()

func reset():
	set_process(is_visible_in_tree())
	set_process_input(is_visible_in_tree())
	cell=START; selected=false; elapsed=0.; dwell=0.; steps=0; frame=-1
	beat=-1; age=0.
	for voice in voices: voice.stop()
	print_on_glass.hide()
	queue_redraw()

static func illuminated(at: Vector2i) -> bool:
	if at.x<8: return (at.x*13+at.y*17)%11 in [0,3,5]
	return (at.x-8+at.y*3)%7==0

static func center(at: Vector2i) -> Vector2:
	var axis=FRONT/8. if at.x<8 else SIDE/4.
	return CORNER+axis*(at.x%8+.53)+Vector2(0,27.5+at.y*34.)

static func under(point: Vector2) -> Vector2i:
	# Invert the two sloping elevations, including the gaps between panes.
	var offset=point-CORNER
	var front=offset.x<=0
	var axis=FRONT if front else SIDE
	var u=offset.x/axis.x
	var y=(offset.y-axis.y*u-10.5)/34.
	if u<0. or u>=1. or y<0. or y>=11.: return Vector2i(-1,-1)
	return Vector2i(int(u*8.) if front else 8+int(u*4.),int(y))

func _input(event):
	if not event is InputEventMouse or size.x<1. or size.y<1.: return
	var tap=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed
	if not tap and not event is InputEventMouseMotion: return
	var point=make_canvas_position_local(event.position)*SHEET/size
	var target=under(point)
	if tap and Rect2(ORIGIN,Vector2(522,262)).has_point(point): target=cell
	if target.x<0: return
	if cell!=target or not selected:
		cell=target; selected=true; dwell=0.; steps+=1
		queue_redraw()
	if tap and (beat<0 or beat==2 and age>1.):
		knock_at=cell
		strike(0)

func strike(index: int):
	beat=index; age=0.
	voices[beat].play()
	print_on_glass.visible=beat==2
	queue_redraw()

func advance_reply(delta: float):
	if beat<0: return
	age+=delta
	if beat==0 and age>=REPLY_DELAY: strike(1)
	elif beat==1 and age>=EXTRA_DELAY: strike(2)
	elif beat==2 and age>=4.:
		print_on_glass.hide()
		beat=-1

func _process(delta):
	elapsed+=delta
	dwell+=delta
	advance_reply(delta)
	# An unhurried stop-motion exposure; no continuous repaint of the poster.
	var next=int(elapsed*10.)
	if frame!=next:
		frame=next; queue_redraw()

func block(x: float,y: float,w: float,h: float,ink: Color):
	draw_rect(Rect2(x,y,w,h),ink)

func shape(points: Array,ink: Color):
	draw_colored_polygon(PackedVector2Array(points),ink)

func person(x: float,y: float,ink: Color):
	# A leaning shoulder, not a jump cut. The coat passes behind the mullion.
	var tilt=sin(elapsed*.74)*4.
	var p=Vector2(x,y)
	draw_circle(p+Vector2(tilt,0),20,ink)
	shape([p+Vector2(tilt-19,-7),p+Vector2(tilt+18,-9),p+Vector2(tilt+15,23),p+Vector2(7,30),p+Vector2(8,37),p+Vector2(34,44),p+Vector2(43,53),p+Vector2(52,149),p+Vector2(-52,149),p+Vector2(-42,59),p+Vector2(-35,48),p+Vector2(-12,35),p+Vector2(-10,25),p+Vector2(tilt-15,18)],ink)

func room():
	var index=cell.y*12+cell.x
	var dark=not illuminated(cell)
	var light=Color("e29864") if cell==START else Color("656f75") if dark else Color("d4b98b")
	var mid=Color("333a41") if dark and cell!=START else Color("8f543e") if cell==START else Color("8d7054")
	block(0,0,522,262,BLACK)
	block(10,10,502,230,mid)
	# The ceiling lamp throws a widening cone across the wallpaper.
	var lamp=128+index%101
	for i in 16:
		var t=i/15.
		var extent=175.-t*126.
		shape([Vector2(lamp-33,45),Vector2(lamp+33,45),Vector2(lamp+extent,235),Vector2(maxf(10,lamp-extent),235)],Color(light,.105))
	block(lamp-1,8,3,35,BLACK)
	shape([Vector2(lamp-12,24),Vector2(lamp+12,24),Vector2(lamp+42,49),Vector2(lamp-42,49)],BLACK)
	block(lamp-23,49,46,4,light)
	for k in 24: block(15+k*21,11,1,217,Color(BLACK,.11))
	# A clock, cupboard and a different arrangement of belongings per room.
	draw_circle(Vector2(390,98),26,Color(BLACK,.65))
	draw_circle(Vector2(389,97),21,Color(light,.53))
	draw_line(Vector2(389,97),Vector2(389,80),BLACK,2)
	draw_line(Vector2(389,97),Vector2(378,106),BLACK,3)
	var hand=Vector2.UP.rotated(floorf(elapsed)*TAU/60.)
	draw_line(Vector2(389,97)-hand*4.,Vector2(389,97)+hand*18.,Color("9f3426"),1.5,true)
	block(354,189,154,47,BLACK)
	for i in 9:
		var h=13+(index*27+i*17)%31
		block(373+i*9,190-h,8,h,Color(BLACK,.85))
	if index%3==0:
		block(55,137,85,62,BLACK)
		block(61,143,54,47,Color(light,.47+sin(elapsed*3.)*.09))
		draw_line(Vector2(99,139),Vector2(67,108),BLACK,2)
		draw_line(Vector2(99,139),Vector2(124,110),BLACK,2)
	elif index%3==1:
		for j in 8:
			var base=Vector2(103,182)
			var tip=base+Vector2(sin(j*2.4)*55,-29.-(j*17)%62)
			draw_line(base,tip,BLACK,2)
			shape([tip,tip+Vector2(-17,-4),tip+Vector2(-28,-19),tip+Vector2(-6,-10)],BLACK)
		block(79,173,47,27,BLACK)
	else:
		block(70,92,58,70,Color(BLACK,.64))
		block(76,98,46,57,Color(light,.35))
	block(12,200,165,34,BLACK)
	var watching=cell.y==4 or steps>=3 and beat<0
	if watching:
		var time=dwell if selected else elapsed-2.5
		var lean=smoothstep(.65,2.35,time)-smoothstep(5.8,7.8,time)
		if lean>0.:
			person(281.-lean*83.,91.+cos(elapsed*.77)*2.,Color(BLACK,lean*.96))
	# Glass, blinds, rain and frame stay in front of the moving shadow.
	for i in 56:
		var at=Vector2(17+(i*71)%485,12+fmod(i*53.+elapsed*(5+i%7),194.))
		draw_line(at,at+Vector2(-3,4+(i*3)%17),Color(PAPER,.18 if i%3==0 else .09),1.1)
	var blinds=4+index%5
	for i in blinds: block(11,11+i*10,500,7,Color(BLACK,.75))
	block(260,8,19,230,BLACK)
	block(256,8,3,230,Color(PAPER,.28))
	block(10,9,502,15,BLACK)
	block(10,232,502,12,BLACK)
	block(9,244,504,2,Color(mid,.82))
	for i in 10:
		block(10+i*4,15,5,223,Color(BLACK,.96-i*.065))
		block(508-i*5,13,5,225,Color(BLACK,.96-i*.065))
	for y in range(14,232,4): block(10,y,502,1,Color(BLACK,.13))

func _draw():
	if not is_visible_in_tree(): return
	var scale_factor=size/SHEET
	if beat==2:
		print_on_glass.position=(ORIGIN+Vector2(299,27))*scale_factor
		print_on_glass.size=Vector2(137,205)*scale_factor
		print_on_glass.modulate=Color(PAPER,.84*(1.-smoothstep(1.,4.,age)))
	draw_set_transform(ORIGIN*scale_factor,0,scale_factor)
	room()
	draw_rect(Rect2(.5,.5,521,261),Color("6b5a4c"),false,1.)
	# Two registration marks and the room number are ink on the print.
	block(18,20,113,34,BLACK)
	draw_string(Type.INDEX,Vector2(31,44),"%02d F    /    %02d"%[11-cell.y,cell.x+1],HORIZONTAL_ALIGNMENT_LEFT,-1,18,PAPER)
	var pulse=.74+.18*sin(elapsed*2.6)
	draw_circle(Vector2(485,38),4.,Color(RED,pulse))
	if beat>=0:
		var impact=1.-smoothstep(0.,.5,age)
		if beat==2: draw_rect(Rect2(10,10,501,226),Color(BLACK,.48*(1.-smoothstep(.1,3.,age))))
		if impact>0.:
			var hit=Vector2(369,123) if beat==2 else Vector2(202,119)
			draw_arc(hit,7.+age*113.,0,TAU,40,Color(PAPER,impact*.76),2.,true)
	draw_set_transform(Vector2.ZERO,0,scale_factor)
	var at=center(cell)
	if beat>=0:
		# The first answer repeats the chosen address. The uninvited
		# second tap ALWAYS comes from the supposedly empty seventh floor.
		var source=center(START if beat==2 else knock_at)
		var fade=1.-smoothstep(.2,2.4 if beat==2 else .62,age)
		var color=RED if beat==2 else PAPER
		draw_arc(source,14.+minf(age,1.)*47.,0,TAU,40,Color(color,fade),2.,true)
		if beat==2:
			draw_circle(source,6.,Color(PAPER,fade))
			draw_arc(source,11.+minf(age,1.)*25.,0,TAU,40,Color(PAPER,fade*.9),1.5,true)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner=at+Vector2(x*18,y*18)
			draw_line(corner,corner-Vector2(x*9,0),PAPER,2.)
			draw_line(corner,corner-Vector2(0,y*9),PAPER,2.)
	draw_rect(Rect2(at-Vector2(14,14),Vector2(28,28)),Color(RED,.3*pulse))
	draw_circle(Vector2(807,at.y),4.,PAPER)
	draw_dashed_line(Vector2(816,at.y),Vector2(at.x-23,at.y),Color(PAPER,.54),1.2,5.)
	draw_string(Type.INDEX,Vector2(785,at.y-12),"%02d F"%(11-cell.y),HORIZONTAL_ALIGNMENT_LEFT,-1,18,BLACK)
	var note="值班记录  /  七楼已清空。"
	if beat==0: note="叩。"
	elif beat==1: note="回声  /  %d 楼。"%(11-knock_at.y)
	elif beat==2: note="多了一声。是七楼。"
	draw_string(Type.BODY,Vector2(96,620),note,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Type.RED if beat==2 else Type.INK)
	if not is_processing_input(): return
	draw_string(Type.BODY,Vector2(376,620),"移动查看",HORIZONTAL_ALIGNMENT_RIGHT,101,17,Type.MUTED)
	draw_line(Vector2(495,599),Vector2(495,625),Color("565354"),1.)
	draw_arc(Vector2(520,609),8,PI,TAU,16,Type.WARM,1.6,true)
	draw_arc(Vector2(520,616),8,0,PI,16,Type.WARM,1.6,true)
	for edge in [512,528]: draw_line(Vector2(edge,609),Vector2(edge,616),Type.WARM,1.6,true)
	draw_line(Vector2(520,604),Vector2(520,610),Type.WARM,2.)
	draw_string(Type.BODY,Vector2(539,620),"单击敲窗",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Type.WARM)
