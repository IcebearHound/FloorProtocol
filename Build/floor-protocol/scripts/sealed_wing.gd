extends Node3D

var world: Node3D
var walkable: Array[Rect2]=[]
var relays={}
var lamps=[]
const RELAY_POS={"relay_office":Vector3(-9,1.4,-37.6),"relay_ward":Vector3(23,1.4,-45.6),"relay_pump":Vector3(12,1.4,-59.6)}
const RELAY_NAMES={"relay_office":"西区通信", "relay_ward":"隔离区负压", "relay_pump":"泵房旁路"}
var ROUTE_POINTS: Array[Vector3]=[]

func floor_section(r: Rect2):
	walkable.append(r.grow(.1))
	world.floor_room(r.get_center(),r.size)

func partition(a: Vector2,b: Vector2,openings: Array=[]):
	var direction=(b-a).normalized()
	var total=a.distance_to(b)
	var cursor=0.0
	openings.sort_custom(func(x,y): return x<y)
	for gap in openings+[total+1.4]:
		var end=minf(total,float(gap)-1.4)
		if end>cursor:
			var center=a+direction*(cursor+end)*.5
			world.wall(Vector3(center.x,1.6,center.y),Vector3(end-cursor,3.2,.18) if absf(direction.x)>.5 else Vector3(.18,3.2,end-cursor))
		if gap<total:
			var p=a+direction*gap
			world.box(Vector3(p.x,2.91,p.y),Vector3(2.8,.56,.24) if absf(direction.x)>.5 else Vector3(.24,.56,2.8),world.mats.black,true)
		cursor=float(gap)+1.4

func fixture(pos: Vector3,energy: float=.6,red: bool=false):
	world.fixture(pos,false,energy)
	var f=world.fixtures[-1]
	f.color=Color("ce644c") if red else Color("93a992")
	f.light.omni_range=5.3
	f.light.distance_fade_enabled=true
	f.light.distance_fade_begin=28
	f.light.distance_fade_length=8
	lamps.append(f)

func prop(key: String,p: Vector3,height: float=1,rotation_y: float=0,solid: bool=true):
	return world.library.place(self,key,p,height,1,rotation_y,solid)

func signboard(title: String,subtitle: String,p: Vector3,angle: float=0):
	var n=world.box(p,Vector3(2.55,.57,.08),world.mats.black)
	n.rotation.y=angle
	var normal=Vector3(sin(angle),0,cos(angle))
	world.text3(title,p+normal*.06+Vector3(0,.09,0),32,Color("d9c491"),angle,.006,true)
	world.text3(subtitle,p+normal*.061+Vector3(0,-.17,0),17,Color("81988b"),angle,.004,true)
	for side in [-1,1]:
		var hanger=p+Vector3(cos(angle)*side*.85,.29,-sin(angle)*side*.85)
		world.tube(hanger,Vector3(hanger.x,3.18,hanger.z),.018,world.mats.trim)

func room(r: Rect2,left_doors: Array,right_doors: Array,north_doors: Array=[],south_doors: Array=[]):
	floor_section(r)
	partition(r.position,Vector2(r.end.x,r.position.y),north_doors)
	partition(Vector2(r.position.x,r.end.y),r.end,south_doors)
	partition(r.position,Vector2(r.position.x,r.end.y),left_doors)
	partition(Vector2(r.end.x,r.position.y),r.end,right_doors)

func build():
	ROUTE_POINTS=world.layout.routes
	# Identifiable working installations anchor exploration; dressing never blocks their approach.
	for key in RELAY_POS:
		var p=RELAY_POS[key]
		world.box(p,Vector3(1.3,1.6,.42),world.mats.trim,true)
		world.box(p+Vector3(0,.05,.23),Vector3(1.08,.92,.06),world.mats.black)
		var led=world.box(p+Vector3(.36,.32,.28),Vector3(.12,.12,.025),world.mats.red_emit)
		relays[key]=led
		world.target(key,p+Vector3(0,0,.40),RELAY_NAMES[key]+" · 按住 E 重启",Vector3(1.1,1.1,.22))
		world.text3(RELAY_NAMES[key],p+Vector3(0,.93,.25),28,Color("d9c491"))

func reset():
	world.game.state["wing_relays"]={"relay_office":false,"relay_ward":false,"relay_pump":false}

static func throw_duration(key: String) -> float:
	return 1.15 if key=="relay_pump" else 4.

func hold(p,key: String,delta: float) -> bool:
	if not RELAY_POS.has(key): return false
	var s=world.game.state
	if s.wing_relays.get(key,false): return true
	if not s.power_done or not world.game.facilities.ready_for(key):
		p.hold_progress=0
		return true
	p.hold_progress+=delta
	if p.hold_progress>=throw_duration(key):
		s.wing_relays[key]=true
		p.hold_progress=0
		world.game.task_complete(RELAY_NAMES[key]+"已恢复",p.peer_id)
		world.game.broadcast_sound("power",world.targets[key].position)
		world.game.director.add_pressure(12)
	return true

func complete() -> bool:
	return world.game.state.get("wing_relays",{}).values().count(true)==3

func _process(_delta):
	if world.game.state.is_empty(): return
	for key in relays:
		var done=world.game.state.get("wing_relays",{}).get(key,false)
		relays[key].material_override=world.mats.emit if done else world.mats.red_emit
		world.targets[key].title=RELAY_NAMES[key]+(" · 已恢复" if done else " · 先恢复主配电" if not world.game.state.get("power_done",false) else " · 先完成区域设施检修" if not world.game.facilities.ready_for(key) else " · 按住 E 重启")
