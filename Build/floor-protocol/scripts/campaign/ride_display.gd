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
var inspecting=false
var place=0
var hud=StyleBoxFlat.new()
var readout=[]
var energy=""
var low=false
var service_hint=""
var trip=false
var goal=false
var more=0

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
	vehicle=rec.v; place=rec.seat; passenger=place!=0
	visible=not c.game.ui_block and c.modal_key!="handbook" and c.game.pointer.gameplay() and c.actions.talking.is_empty()
	if not visible: return
	# No need to rebuild the 33 ticks and shape every caption while
	# cruising straight. Stop prompts still change at the exact metre.
	var m=vehicle.motion
	trip=Round.assignment(c.public,vehicle.key)
	goal=trip and Round.at_stop(vehicle.key,vehicle.frame.origin-c.ORIGIN)
	more=maxi(0,ceili(Round.INFO[Round.kind(vehicle.key)].distance-vehicle.meters)) if goal else 0
	var value=c.rides.service.level(c,vehicle)
	low=value<=Round.Power.WARNING
	energy=("油 " if vehicle.motor else "电 ")+Round.Power.reading(value,vehicle.motor,vehicle.code)
	service_hint=""
	if not passenger:
		if vehicle.motor and c.rides.service.in_lane(c,vehicle) and value<100.:
			service_hint="%s 下车 · 按住 %s 加油"%[Caps.label("E"),Caps.label("R")]
		elif not vehicle.motor and Round.Power.bay(vehicle.frame.origin-c.ORIGIN)>=0 and not c.public.flags.get("garage_front_open",false):
			service_hint="先下车打开卷帘门"
		elif low: service_hint="低油 · 前往加油站 02 岛" if vehicle.motor else "低电 · 返回 101 车库"
	var next: Array
	if vehicle.car:
		inspecting=not c.game.ride_first_person and (rec.glance or absf(rec.orbit)>.18)
		next=[vehicle.key,energy,low,service_hint,place,Caps.active,roundi(absf(m.speed)*3.6),roundi(m.rpm/100.),m.gear,m.speed<-.065,
			m.skid>.45,vehicle.boost,vehicle.seats.duplicate(),vehicle.locked,vehicle.rolling(),vehicle.parking,vehicle.bump>0.,inspecting]
	else:
		next=[vehicle.key,energy,low,service_hint,passenger,vehicle.motor and vehicle.seats[1]>0,Caps.active,Caps.cursor,
			m.speed,roundi(m.tilt*1760.),absf(m.tilt)>=m.WARNING,m.cut>0.,vehicle.bump>0.,
			vehicle.parking,vehicle.clean,trip,goal,more]
	if next!=readout:
		readout=next
		queue_redraw()

func caption(at: Vector2,value: String,tone: Color,px=16,span=-1.):
	draw_string(get_theme_default_font(),at,value,HORIZONTAL_ALIGNMENT_CENTER if span>0 else HORIZONTAL_ALIGNMENT_LEFT,span,px,tone)

func _draw():
	if not is_instance_valid(c) or vehicle==null or not is_instance_valid(vehicle.body): return
	if vehicle.car: draw_car(); return
	var m=vehicle.motion
	var motor=vehicle.motor
	var fill=absf(m.tilt)
	var ink=ALERT if fill>=m.WARNING or m.cut>0. else GREEN
	var base=Vector2(roundf(size.x*.5-263.),size.y-106.)
	var extra=27. if trip else 0.
	draw_style_box(hud,Rect2(base-Vector2(0,extra),Vector2(526,89+extra)))
	if trip: receipt(base)
	var dial=base+Vector2(54,47)
	var theta=-PI*1.23
	draw_arc(dial,35,theta,theta+PI*1.46,48,Color("394844"),4,true)
	draw_arc(dial,35,theta,theta+PI*1.46*minf(1.,absf(m.speed)/m.SPRINT[int(motor)]),48,AMBER,4,true)
	caption(dial+Vector2(-36,4),str(roundi(absf(m.speed)*3.6)),TEXT,28,72)
	caption(dial+Vector2(-36,22),"km/h" if m.speed>=-.05 else "倒车",AMBER,13,72)
	var state="后座" if passenger else ("双载" if motor and vehicle.seats[1]>0 else "摩托" if motor else "平衡车")
	caption(base+Vector2(112,27),state,AMBER,17)
	caption(base+Vector2(177,27),energy,ALERT if low else GREEN,16,102)
	var hint="低速自稳" if absf(m.speed)<3. else "巡航平稳"
	if absf(m.speed)>m.CRUISE[int(motor)]+.3: hint="高速 · 弯前收速"
	if fill>=m.WARNING: hint="向左压或收油" if m.tilt>0 else "向右压或收油"
	if m.cut>0.: hint="正在扶正 · 松开转向"
	elif vehicle.bump>0. and absf(m.speed)<1.: hint="道路受阻 · 调整方向" if not passenger else "道路受阻"
	elif vehicle.parking: hint="减速靠停"
	elif passenger: hint="驾驶员控制方向"
	elif service_hint!="" and fill<m.WARNING:
		hint=service_hint; ink=AMBER if low else GREEN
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
	var keys="W/S 行驶  A/D 转向  Shift 加速  空格 刹车  Tab 手机  E 下车"
	if passenger: keys="鼠标环顾    Tab 手机    E 请驾驶员靠停并下车"
	if Caps.active:
		keys="右摇杆环顾    LB 手机    RT 请驾驶员靠停并下车" if passenger else "左摇杆行驶与转向   L3 加速   A 刹车   LB 手机   RT 下车"
	caption(base+Vector2(95,76),keys,DIM,15,423)

func draw_car():
	var v=vehicle; var m=v.motion
	var speed=roundi(absf(m.speed)*3.6)
	var rpm=clampf(m.rpm/7700.,0.,1.)
	var accent=ALERT if rpm>.91 else AMBER if v.boost else GREEN
	var origin=Vector2(roundf(size.x*.5)-298.,size.y-143.)
	draw_set_transform(origin)
	draw_style_box(hud,Rect2(0,0,596,125))
	var gear="P" if v.seats[0]==0 or (v.parking or v.locked) and not v.rolling() else "R" if m.speed<-.065 else str(m.gear)
	var dial=Vector2(63,64)
	var start=-PI*1.2
	for tick in 36:
		var a=start+PI*1.4*tick/35.
		var d=Vector2.from_angle(a)
		var tint=Color("42534f") if tick>rpm*35. else ALERT if tick>31 else accent
		draw_line(dial+d*44.,dial+d*(53. if tick%5==0 else 50.),tint,3.1,true)
	caption(dial+Vector2(-46,4),str(speed),TEXT,34,92)
	caption(dial+Vector2(-39,24),"km/h",DIM,14,78)
	caption(Vector2(114,43),gear,accent,28,43)
	caption(Vector2(109,65),"运动" if v.boost else "标准",DIM,14,54)
	var rail=Vector2(177.,18.)
	draw_line(Vector2(168,16),Vector2(168,82),Color("3b4843"),1.)
	var model=Round.Cars.name_for(v.code)
	caption(rail+Vector2(5,14),model,TEXT,19,275)
	var rev="%d rpm"%(roundi(m.rpm/100.)*100)
	caption(rail+Vector2(5,40),rev,DIM,14)
	caption(rail+Vector2(120,40),energy,ALERT if low else GREEN,15)
	var fuel=clampf(c.rides.service.level(c,v)/100.,0.,1.)
	draw_rect(Rect2(183,71,231,5),Color("3b4843"))
	draw_rect(Rect2(183,71,231*fuel,5),ALERT if low else GREEN)
	var seat_name=Round.Cars.place(v.code,place)
	caption(Vector2(433,31),seat_name,AMBER,15,86)
	caption(Vector2(433,57),"%d / %d 座"%[v.seats.size()-v.seats.count(0),v.seats.size()],DIM,14,86)
	var rows=Round.Cars.MODELS[v.code].rows.size()
	for i in v.seats.size():
		var hip=Round.Cars.hip(v.code,i)
		var r=Round.Cars.row_at(v.code,i)
		var at=Vector2(548.+signf(hip.x)*17.,45.+(r-(rows-1)*.5)*21.)
		var ink=AMBER if i==place else GREEN if v.seats[i]>0 else Color("50635d")
		draw_rect(Rect2(at-Vector2(5,7),Vector2(10,10)),ink)
		draw_rect(Rect2(at+Vector2(-6,5),Vector2(12,3)),ink)
	draw_line(Vector2(19,87),Vector2(577,87),Color("394843"))
	var keys="W / S 前进倒车    A / D 转向    Shift 运动    空格 手刹    C 视角    E 下车"
	if Caps.active: keys="RT 加速    LT 制动倒车    左摇杆转向    L3 运动    A 手刹    ← 视角    Y 下车"
	var tone=DIM
	if passenger:
		keys="右摇杆环顾    ← 视角    LB 手机    Y 请求停车下车" if Caps.active else "鼠标环顾    C 视角    Tab 手机    E 请求停车下车"
		if v.seats[0]==0:
			if v.powered and c.rides.local_manager(v.key):
				keys="X 接手驾驶    Y 下车" if Caps.active else "F 接手驾驶    E 下车"
			else: keys=("等车主驾驶" if v.powered else "油量耗尽")+"    "+("Y" if Caps.active else "E")+" 下车"
	if v.parking:
		keys="减速靠停" if v.rolling() else "正在下车"
		tone=AMBER
	elif v.locked: keys="请等乘员坐稳、车门关闭"
	elif v.bump>0. and speed<2: keys="前方受阻，换向后再起步"; tone=ALERT
	elif not passenger and service_hint!="" and speed<6: keys=service_hint; tone=AMBER
	elif m.skid>.45 and not passenger: keys="后轮打滑 · 松开手刹，反打方向"; tone=AMBER
	elif inspecting and v.seats[0]!=0 and speed<6:
		keys="→ 回正    按住 R3 回望    ← 视角    Y 下车" if Caps.active else "G 回正    按住 Alt 回望    C 视角    E 下车"
	caption(Vector2(15,112),keys,tone,16,566)
	draw_set_transform(Vector2.ZERO)

# WorldMarkers owns steering. Keep the fare and the stop action with
# the controls instead of running a second compass above the road.
func receipt(base: Vector2):
	var info=Round.INFO[Round.kind(vehicle.key)]
	var text=info.title+"  ·  "+("平稳奖 ¥%d"%Round.CLEAN_BONUS if vehicle.clean else "巡线中")
	if goal:
		if more>0: text+="    /    巡线还差 %d 米"%more
		elif passenger: text+="    /    等驾驶员停稳签收"
		else: text+="    /    "+Caps.label("空格")+" 刹车停稳签收"
	draw_line(base+Vector2(16,0),base+Vector2(510,0),Color("766e54"),1.)
	caption(base+Vector2(8,-7),text,GREEN if goal else DIM,15,510)
