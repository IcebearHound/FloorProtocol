extends Control
## One clear lower-right instrument cluster for both camera positions.
## The left rail belongs to vitals; the steering wheel and grips stay in view.
const Caps=preload("res://scripts/pad_caps.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
const Type=preload("res://scripts/registry_skin.gd")
const ICE=Color("55e2ff")
const HOT=Color("ff367d")
const AMBER=Color("ffce61")
const ALERT=Color("ff765d")
const TEXT=Color.WHITE
const DIM=Color("e1e9f6")
const EDGE=Color("080b19bb")
const START=-PI*.95
const SWEEP=PI*1.04
const REDLINE=.875
var c
var vehicle
var passenger=false
var inspecting=false
var inside=false
var rear=false
var place=0
var face=FontVariation.new()
var readout=[]
var energy=""
var charge=0.
var trial=false
var low=false
var service_hint=""
var trip=false
var goal=false
var more=0
var tutorial=false
var view_tip=""

func prepare(chapter):
	c=chapter
	name="WatchRoundInstruments"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.prompt.get_parent().add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.base_font=Type.INDEX
	face.variation_opentype={"weight":620}
	face.variation_transform=Transform2D(Vector2(1.,.16),Vector2.DOWN,Vector2.ZERO)
	hide()

func present(rec: Dictionary):
	vehicle=rec.v; place=rec.seat; passenger=place!=0
	visible=not c.game.ui_block and c.modal_key!="handbook" and c.game.pointer.gameplay() and c.actions.talking.is_empty()
	if not visible: return
	inside=rec.get("cabin")!=null and rec.cabin.active
	rear=inside and rec.cabin.rear
	view_tip=""
	if rec.get("cabin")!=null and rec.time<rec.cabin.hint_until and not rear:
		if inside: view_tip="按住 %s 回望"%Caps.label("Alt")
		elif rec.eye and not c.game.ride_first_person: view_tip="离开障碍后恢复跟车"
	var m=vehicle.motion
	trip=Round.assignment(c.public,vehicle.key)
	goal=trip and Round.at_stop(vehicle.key,vehicle.frame.origin-c.ORIGIN)
	more=maxi(0,ceili(Round.INFO[Round.kind(vehicle.key)].distance-vehicle.meters)) if goal else 0
	var value=c.rides.service.level(c,vehicle)
	charge=clampf(value/100.,0.,1.)
	low=value<=Round.Power.WARNING
	energy=("油 " if vehicle.motor else "电 ")+Round.Power.reading(value,vehicle.motor,vehicle.code)
	service_hint=""
	trial=c.rides.trials.leases.has(vehicle.key)
	if trial:
		var seconds=c.rides.trials.remaining(c,vehicle.key)
		energy="试驾 %d:%02d"%[seconds/60,seconds%60]
		charge=float(seconds)/c.rides.trials.DRIVE
		low=seconds<=15
		if vehicle.shutter_brake: service_hint="卷帘上升中 · 等待通行"
		elif low: service_hint="即将到时 · 减速还车"
	elif not passenger:
		if vehicle.motor and c.rides.service.in_lane(c,vehicle) and value<100.:
			service_hint="%s 下车 · 按住 %s 加油"%[exit_key(),Caps.label("R")]
		elif vehicle.shutter_brake:
			service_hint="卷帘上升中 · 等待通行"
		elif not vehicle.motor and Round.Power.nearby(vehicle.frame.origin-c.ORIGIN)>=0:
			var service=c.rides.service
			if Round.Power.coupled(vehicle.frame.origin-c.ORIGIN)>=0 and not c.public.flags.get("garage_front_open",false):
				service_hint=c.rides.shutter_hint()
			elif service.capture_bay(c.rides,vehicle,service.open_bays(c.rides))>=0:
				service_hint=exit_key()+" 下车 · 自动停靠"+("充电" if c.phone_power.chargers_powered(c.public) else " · 断电")
		elif low: service_hint="低油 · 前往加油站 02 岛" if vehicle.motor else "低电 · 返回 101 车库"
	# Teach on entry and at rest. Only driving cues remain on the open road.
	tutorial=rec.time<5. or absf(m.speed)<1.
	var next=[vehicle.key,energy,low,service_hint,place,Caps.active,Caps.cursor,inside,rear,tutorial,view_tip,
		roundi(absf(m.speed)*3.6),vehicle.seats.duplicate(),vehicle.parking,vehicle.bump>0.,vehicle.boost]
	if vehicle.car:
		inspecting=not c.game.ride_first_person and (rec.glance or absf(rec.orbit)>.18)
		next.append_array([roundi(m.rpm/25.),roundi(m.rpm/100.),m.rpm>=7000.,m.gear,m.speed<-.065,
			m.skid>.45,vehicle.locked,vehicle.rolling(),vehicle.powered,inspecting])
	else:
		inspecting=false
		next.append_array([m.speed,roundi(m.tilt*120.),absf(m.tilt)>=m.WARNING,m.cut>0.,vehicle.clean,trip,goal,more])
	if next!=readout:
		readout=next
		queue_redraw()

# Anchor to the ink, not a rectangular control. Thin local outlines survive
# both white headlight glare and the unlit garage without dimming the road.
func label_at(x: float,y: float,value: String,px: int,tone: Color=TEXT,font: Font=Type.BODY,center=false):
	if value.is_empty(): return
	var width=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var pen=Vector2(roundf(x-width*(.5 if center else 1.)),y)
	draw_string_outline(font,pen,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(EDGE,EDGE.a*tone.a))
	draw_string(font,pen,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func strike(a: Vector2,b: Vector2,tone: Color,width: float):
	draw_line(a,b,EDGE,width+2.,true)
	draw_line(a,b,tone,width,true)

func dial(amount: float,stage: String,mode: String,accent: Color):
	var end=START+SWEEP
	var tip=START+SWEEP*amount
	var limit=START+SWEEP*REDLINE
	draw_arc(Vector2.ZERO,90.,START,end,64,EDGE,9.,true)
	draw_arc(Vector2.ZERO,90.,START,end,64,Color(TEXT,.35),5.,true)
	if vehicle.car: draw_arc(Vector2.ZERO,90.,limit,end,12,Color(HOT,.85),5.,true)
	if amount>0.:
		draw_arc(Vector2.ZERO,90.,START,tip,64,accent,6.,true)
	for i in 33:
		var d=Vector2.from_angle(START+SWEEP*i/32.)
		var major=i%4==0
		var tone=HOT if vehicle.car and i>=28 else TEXT if major or i<=amount*32. else Color(TEXT,.58)
		strike(d*97.,d*(105. if major else 101.),tone,2.5 if major else 1.3)
	var pointer=Vector2.from_angle(tip)
	strike(pointer*81.,pointer*105.,TEXT,3.)
	# Fixed digit centres avoid shifting the entire number on a 9 -> 10.
	var speed=str(roundi(absf(vehicle.motion.speed)*3.6))
	for i in 3:
		var idx=i+speed.length()-3
		label_at(-21.+33.*i,8.,speed[idx] if idx>=0 else "0",61,TEXT if idx>=0 else Color(TEXT,.32),face,true)
	label_at(16.,29.,"KM/H",16,TEXT,face,true)
	label_at(-65.,5.,stage,37,accent,face,true)
	label_at(-63.,28.,mode,14,DIM,Type.BODY,true)
	strike(Vector2(-48,6),Vector2(-42,-28),Color(TEXT,.74),1.5)

func _draw():
	if not is_instance_valid(c) or vehicle==null or not is_instance_valid(vehicle.body): return
	draw_set_transform(size-Vector2(136,56))
	if vehicle.car: draw_car()
	else: draw_ride()
	if tutorial or inspecting or rear or not view_tip.is_empty() or passenger and vehicle.seats[0]==0:
		label_at(-118.,31.,controls(),15,DIM)
	draw_set_transform(Vector2.ZERO)

func exit_key() -> String:
	return ("Y" if vehicle.car else Caps.label("E")) if Caps.active else "Esc"

func controls() -> String:
	if rear: return "松开 %s 返回前方"%Caps.label("Alt")
	if not view_tip.is_empty(): return view_tip
	var request_stop=passenger and vehicle.seats[0]!=0
	var action="还车" if trial else "下车"
	if inside: return "%s 跟车   %s 回正   %s %s"%[Caps.label("C"),Caps.label("G"),exit_key(),"靠停下车" if request_stop else action]
	var leave=exit_key()+" "+("请求停车下车" if request_stop else action)
	var view=Caps.label("C")+" 视角"
	if passenger: return ("右摇杆" if Caps.active else "鼠标")+" 环顾    "+view+"    "+Caps.label("Tab")+" 手机    "+leave
	if inspecting: return "%s 回正    按住 %s 回望    %s    %s"%[Caps.label("G"),Caps.label("Alt"),view,leave]
	if vehicle.car:
		var drive="RT 加速    LT 制动倒车    左摇杆转向    L3 运动    A 手刹" if Caps.active else "W / S 前进倒车    A / D 转向    Shift 运动    空格 手刹"
		return drive+"    "+view+"    "+leave
	var ride="左摇杆行驶    L3 加速    A 刹车" if Caps.active else "WASD 行驶    Shift 加速    空格 刹车"
	return ride+"    "+view+"    "+Caps.label("Tab")+" 手机    "+leave

func fuel():
	var tone=ALERT if low else ICE
	label_at(-118.,-9.,energy,16,ALERT if low else TEXT)
	var start=Vector2(-277,2)
	strike(start,start+Vector2(159,0),Color(TEXT,.42),3.)
	if charge>0.: draw_line(start,start+Vector2(159.*charge,0),tone,3.,true)

func trial_title() -> String:
	if (tutorial or inspecting) and not rear and view_tip.is_empty(): return "单人试驾"
	return "单人试驾   "+exit_key()+" 还车"

func seats():
	if trial:
		label_at(-118.,-36.,trial_title(),15,AMBER)
		return
	var v=vehicle
	var caption="%s   %d / %d 座"%[Round.Cars.place(v.code,place),v.seats.size()-v.seats.count(0),v.seats.size()]
	label_at(-157.,-36.,caption,15,DIM)
	var rows=Round.Cars.MODELS[v.code].rows.size()
	for i in v.seats.size():
		var hip=Round.Cars.hip(v.code,i)
		var row=Round.Cars.row_at(v.code,i)
		var at=Vector2(-130.+signf(hip.x)*10.,-42.+(row-(rows-1)*.5)*9.)
		var tone=ICE if i==place else TEXT if v.seats[i]>0 else Color(TEXT,.46)
		draw_circle(at,4.2,EDGE,true,-1,true)
		var filled=i==place or v.seats[i]>0
		draw_circle(at,3.,tone,filled,-1. if filled else 1.3,true)

func draw_car():
	var v=vehicle; var m=v.motion
	var rpm=clampf(m.rpm/8000.,0.,1.)
	var accent=HOT if rpm>=REDLINE else AMBER if v.boost else ICE
	var gear="P" if v.seats[0]==0 or (v.parking or v.locked) and not v.rolling() else "R" if m.speed<-.065 else str(m.gear)
	dial(rpm,gear,"运动" if v.boost else "标准",accent)
	seats()
	fuel()
	label_at(-203.,-9.,"%d RPM"%(roundi(m.rpm/100.)*100),17,accent,face)
	var cue=""
	var tone=AMBER
	if v.parking: cue="减速靠停" if v.rolling() else "正在下车"
	elif v.locked: cue="请等乘员坐稳、车门关闭"
	elif v.bump>0. and absf(m.speed)<.5:
		cue="前方受阻，换向后再起步"; tone=ALERT
	elif not passenger and not service_hint.is_empty() and absf(m.speed)<1.55: cue=service_hint
	elif m.skid>.45 and not passenger: cue="后轮打滑 · 松开手刹，反打方向"
	elif passenger and v.seats[0]==0:
		if v.powered and c.rides.local_manager(v.key): cue="X 接手驾驶" if Caps.active else "F 接手驾驶"
		else: cue="等车主驾驶" if v.powered else "油量耗尽"
	elif rear: cue="后视"; tone=ICE
	elif inside and tutorial:
		tone=DIM
		if passenger: cue="右摇杆环顾    按住 R3 回望" if Caps.active else "鼠标环顾    按住 Alt 回望"
		else: cue="RT 加速    LT 制动倒车    A 手刹" if Caps.active else "W 加速    S 制动倒车    空格 手刹"
	if cue.is_empty(): label_at(-118.,-63.,Round.Cars.name_for(v.code),20,TEXT,face)
	else: label_at(-118.,-63.,cue,16,tone)

func draw_ride():
	var m=vehicle.motion
	var motor=vehicle.motor
	var fill=absf(m.tilt)
	var fast=absf(m.speed)>m.CRUISE[int(motor)]+.3
	var ink=HOT if fill>=m.WARNING or m.cut>0. else AMBER if fast else ICE
	var state="后座" if passenger else ("双载" if motor and vehicle.seats[1]>0 else "摩托" if motor else "平衡车")
	if trial: state=trial_title()
	var stage="R" if m.speed<-.05 else "P" if absf(m.speed)<.12 else "D"
	dial(minf(1.,absf(m.speed)/m.SPRINT[int(motor)]),stage,"高速" if fast else "自稳" if absf(m.speed)<3. else "巡航",ink)
	label_at(-118.,-63.,state+"    "+trip_title() if trip else state,17)
	var hint=""
	if m.cut>0.: hint="正在扶正 · 松开转向"
	elif fill>=m.WARNING: hint="向左压或收油" if m.tilt>0 else "向右压或收油"
	elif vehicle.bump>0. and absf(m.speed)<1.: hint="道路受阻 · 调整方向" if not passenger else "道路受阻"
	elif vehicle.parking: hint="减速靠停"
	elif goal: hint=stop_hint()
	elif not service_hint.is_empty(): hint=service_hint; ink=AMBER
	elif rear: hint="后视"
	elif passenger: hint="驾驶员控制方向"
	elif fast: hint="弯前收速"
	elif absf(m.speed)<.12: hint="停稳后可原地转向"
	label_at(-118.,-36.,hint,16,ink)
	label_at(-118.,-9.,energy,16,ALERT if low else TEXT)
	balance(Vector2(-261.,-15.),ink)

func balance(mid: Vector2,ink: Color):
	var m=vehicle.motion
	for i in range(-10,11):
		var h=6. if i%5==0 else 3.
		var tone=HOT if absi(i)>=6 else DIM
		var at=mid+Vector2(i*6.,0.)
		strike(at-Vector2(0,h),at+Vector2(0,h),tone,1.6)
	var needle=mid+Vector2(m.tilt*60.,0.)
	strike(needle-Vector2(0,9),needle+Vector2(0,9),ink,4.)

# WorldMarkers owns steering. Keep the fare and the stop action here.
func trip_title() -> String:
	var info=Round.INFO[Round.kind(vehicle.key)]
	return info.title+"  ·  "+("平稳奖 ¥%d"%Round.CLEAN_BONUS if vehicle.clean else "巡线中")

func stop_hint() -> String:
	if more>0: return "巡线还差 %d 米"%more
	if passenger: return "等驾驶员停稳签收"
	return Caps.label("空格")+" 刹车停稳签收"
