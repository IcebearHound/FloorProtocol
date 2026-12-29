extends Control
const Caps=preload("res://scripts/pad_caps.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
const AMBER=Color("ffca80")
const GREEN=Color("89e4cb")
const ALERT=Color("ff8466")
const TEXT=Color("fff3dd")
const DIM=Color("c5c6bd")
const INK=Color("101615ec")
var c
var vehicle
var passenger=false
var hud=StyleBoxFlat.new()

func prepare(chapter):
	c=chapter
	name="WatchRoundInstruments"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.prompt.get_parent().add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.bg_color=INK; hud.set_corner_radius_all(14)
	hud.border_color=Color("766e54"); hud.set_border_width_all(1)
	hide()

func present(rec: Dictionary):
	vehicle=rec.v; passenger=rec.seat==1
	visible=not c.game.ui_block and c.game.pointer.gameplay() and c.actions.talking.is_empty()
	if visible: queue_redraw()

func caption(at: Vector2,value: String,tone: Color,px=16,span=-1.):
	draw_string(get_theme_default_font(),at,value,HORIZONTAL_ALIGNMENT_CENTER if span>0 else HORIZONTAL_ALIGNMENT_LEFT,span,px,tone)

func _draw():
	if not is_instance_valid(c) or vehicle==null or not is_instance_valid(vehicle.body): return
	var m=vehicle.motion
	var motor=vehicle.motor
	var fill=absf(m.tilt)
	var ink=ALERT if fill>=m.WARNING or m.cut>0. else GREEN
	var base=Vector2(roundf(size.x*.5-263.),size.y-106.)
	draw_style_box(hud,Rect2(base,Vector2(526,89)))
	var dial=base+Vector2(54,47)
	var theta=-PI*1.23
	draw_arc(dial,35,theta,theta+PI*1.46,48,Color("394844"),4,true)
	draw_arc(dial,35,theta,theta+PI*1.46*minf(1.,absf(m.speed)/m.SPRINT[int(motor)]),48,AMBER,4,true)
	caption(dial+Vector2(-36,4),str(roundi(absf(m.speed)*3.6)),TEXT,28,72)
	caption(dial+Vector2(-36,22),"km/h" if m.speed>=-.05 else "倒车",AMBER,13,72)
	var state="后座" if passenger else ("双载" if motor and vehicle.seats[1]>0 else "摩托" if motor else "平衡车")
	caption(base+Vector2(112,27),state,AMBER,17)
	var hint="低速自稳" if absf(m.speed)<3. else "巡航平稳"
	if absf(m.speed)>m.CRUISE[int(motor)]+.3: hint="高速 · 弯前收速"
	if fill>=m.WARNING: hint="向左压或收油" if m.tilt>0 else "向右压或收油"
	if m.cut>0.: hint="正在扶正 · 松开转向"
	elif vehicle.bump>0.: hint="前路受阻 · 退一点再转向"
	elif vehicle.parking: hint="减速靠停"
	elif passenger: hint="驾驶员控制方向"
	elif absf(m.speed)<.12: hint="停稳后可原地转向"
	caption(base+Vector2(286,27),hint,ink,16,228)
	var mid=base+Vector2(307,44)
	for i in range(-16,17):
		var h=12 if i%5==0 else 7
		var tone=Color("b9654b") if absi(i)>=11 else Color("536860")
		if i==0 or (signi(i)==signf(m.tilt) and absi(i)<=fill*16): tone=ink
		draw_line(mid+Vector2(i*11,-h*.5),mid+Vector2(i*11,h*.5),tone,4,true)
	var needle=mid+Vector2(m.tilt*176,0)
	draw_circle(needle,7,ink,true,-1,true)
	draw_circle(needle,3,INK,true,-1,true)
	var keys="W/S 行驶    A/D 转向    Shift 加速    空格 刹车    E 下车"
	if passenger: keys="鼠标环顾    ·    E 请驾驶员靠停并下车"
	if Caps.active:
		keys="右摇杆环顾   ·   RT 请驾驶员靠停并下车" if passenger else "左摇杆行驶与转向    L3 加速    A 刹车    RT 下车"
	caption(base+Vector2(95,76),keys,DIM,15,423)
	if Round.assignment(c.public,vehicle.key): direction()

func direction():
	var info=Round.INFO[Round.kind(vehicle.key)]
	var here=vehicle.frame.origin-c.ORIGIN
	var guide=Round.guide(vehicle.key,here)
	var diff=guide.offset
	var goal=here.distance_to(info.goal)<=Round.RADIUS
	var more=ceili(info.distance-vehicle.meters)
	var text=guide.text+"  %d m"%roundi(diff.length())
	if goal: text=Caps.label("空格")+" 停稳 · 签收回执" if more<=0 else "巡线还差 %d 米"%more
	var view=c.game.local_player.camera.global_basis.inverse()*diff
	var dir=atan2(view.x,-view.z)
	var at=Vector2(size.x*.5-144.,35.)
	draw_style_box(hud,Rect2(at,Vector2(288,54)))
	var dot=at+Vector2(28,27)
	draw_arc(dot,17,0,TAU,40,Color("71877f"),1.5,true)
	var arrow=Vector2.UP.rotated(dir)
	if goal: draw_circle(dot,6,GREEN,true,-1,true)
	else: draw_colored_polygon([dot+arrow*13.,dot-arrow*9.+arrow.orthogonal()*8.,dot-arrow*5.,dot-arrow*9.-arrow.orthogonal()*8.],AMBER)
	caption(at+Vector2(56,21),info.title+"   /   "+("平稳奖 ¥%d"%preload("res://scripts/campaign/watch_round.gd").CLEAN_BONUS if vehicle.clean else "巡线中"),DIM,13)
	caption(at+Vector2(56,43),text,GREEN if goal else TEXT,17)
