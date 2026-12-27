extends Control
## Passive circular view. Only the host-owned clock and window are displayed.
const Check=preload("res://scripts/campaign/five_day_skill_check.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const WHITE=Color("f0efe0")
const GOLD=Color("edbe85")
const RED=Color("f07b62")
const MUTED=Color("b7b2ad")
var current: Dictionary={}
var heading: Label
var key_label: Label
var hint: Label
var legend: Label
var clock=0.0
var snapshot_clock=-1.0
var snapshot_at=0.0

func _ready():
	name="SkillCheckIndicator"; mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left=-150; offset_right=150; offset_top=-682; offset_bottom=-402
	heading=label(0,18,GOLD); key_label=label(101,28,WHITE); hint=label(148,14,MUTED); legend=label(246,14,MUTED)
	legend.text="白区  成功   ·   金区 ★ 完美"
	Pad.watch(refresh_caps)
	hide()

func refresh_caps():
	if visible and not current.is_empty(): wording(current)

func label(y: float,font_size: int,color: Color) -> Label:
	var node=Label.new(); node.position=Vector2(0,y); node.size=Vector2(300,30)
	node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; node.add_theme_font_size_override("font_size",font_size); node.add_theme_color_override("font_color",color)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE; node.focus_mode=Control.FOCUS_NONE; add_child(node); return node

func reset(): current={}; snapshot_clock=-1; hide()

func present(data: Dictionary):
	if data.is_empty(): reset(); return
	if data.get("round","")!=current.get("round","") or data.phase!=current.get("phase","") or float(data.clock)!=snapshot_clock or data.running!=current.get("running",false):
		snapshot_at=Time.get_ticks_msec()/1000.0; snapshot_clock=float(data.clock)
	current=data; clock=snapshot_clock; show()
	wording(data)

func wording(data: Dictionary):
	var phase=str(data.phase); var paused=not data.get("running",false)
	var titles={"warning":"检定预告 · 准备空格","active":"保持 E · 空格检定","good":"✓ 检定成功","great":"★ 完美检定 · +0.3 秒进度","miss":"检定失误 · −0.4 秒进度"}
	heading.text="已暂停 · 按住 E 继续检定" if paused and phase in ["warning","active"] else str(titles.get(phase,"空格检定"))
	key_label.text="成功" if phase=="good" else "完美" if phase=="great" else "失误" if phase=="miss" else "空格"
	hint.text="继续按住 E 操作" if phase in ["good","great"] else "保持 E · 即将再次检定" if phase=="miss" else "恢复后继续当前指针" if paused else "进入白区时按一次" if phase=="active" else "听到提示音后准备"
	if data.get("submitted",false) and phase in ["warning","active"]: hint.text="正在判定…"
	heading.text=Pad.instruction(heading.text)
	hint.text=Pad.instruction(hint.text)
	key_label.text=Pad.label(key_label.text)
	key_label.visible=phase not in ["warning","active"] or Pad.token("Space").is_empty()
	var color=RED if phase=="miss" else GOLD if phase in ["warning","great"] else WHITE
	key_label.add_theme_color_override("font_color",color); heading.add_theme_color_override("font_color",color)
	queue_redraw()

func _process(_delta: float):
	if not visible or current.is_empty(): return
	# Smooth between remote snapshots, with a short extrapolation limit.
	# This does not feed an angle, success, or work value back to the game.
	clock=snapshot_clock
	if current.phase=="active" and current.get("running",false) and current.get("prediction",false) and not current.get("submitted",false):
		clock=minf(Check.PERIOD,clock+minf(.2,Time.get_ticks_msec()/1000.0-snapshot_at))
	queue_redraw()

func point(turn: float,radius: float) -> Vector2:
	return Vector2(150,132)+Vector2.from_angle(turn*TAU-PI/2)*radius

func _draw():
	if current.is_empty(): return
	var center=Vector2(150,132)
	draw_circle(center,113,Color(0.068,0.067,0.068,.93))
	draw_arc(center,112,0,TAU,96,Color(0.529,0.516,0.526,.55),1.5,true)
	draw_arc(center,85,0,TAU,128,Color(0.366,0.357,0.364,.72),5,true)
	for i in 20: draw_line(point(float(i)/20,96),point(float(i)/20,100),Color(0.485,0.473,0.482,.5),1,true)
	var start=float(current.start); var angle=start*TAU-PI/2
	draw_arc(center,85,angle,angle+Check.WIDTH*TAU,48,WHITE,12,true)
	draw_arc(center,85,angle,angle+Check.GREAT*TAU,16,GOLD,12,true)
	for turn in [start,start+Check.GREAT,start+Check.WIDTH]: draw_line(point(turn,76),point(turn,95),Color("272629"),2,true)
	var star=point(start+Check.GREAT*.5,105)
	draw_line(star-Vector2(3,0),star+Vector2(3,0),GOLD,2,true); draw_line(star-Vector2(0,3),star+Vector2(0,3),GOLD,2,true)
	if current.phase in ["warning","active"]:
		Pad.draw(self,Rect2(130,100,40,40),"Space",WHITE)
		var turn=clock/Check.PERIOD if current.phase=="active" else 0.0
		var needle=GOLD if current.phase=="warning" else WHITE
		draw_line(point(turn,54),point(turn,104),Color.BLACK,6,true)
		draw_line(point(turn,54),point(turn,104),needle,3,true)
		var tip=point(turn,104); var normal=Vector2.from_angle(turn*TAU)
		draw_colored_polygon(PackedVector2Array([tip,point(turn,93)+normal*5,point(turn,93)-normal*5]),needle)
	elif current.phase=="miss": draw_arc(center,103,0,TAU,96,RED,2,true)
