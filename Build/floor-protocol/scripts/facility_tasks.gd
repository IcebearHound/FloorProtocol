extends Node

var game
var scene: Node3D
const VALVES=["facility_inlet","facility_outlet"]
const TEETH=4
var panel
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Terminal=preload("res://scripts/campaign/wall_terminal.gd")
const HEADERS={"facility_office":0,"facility_cold":1}
const EXTRA_TIME=60
const CLEAN_TIME=120

const JOBS={
	"facility_office":{"title":"办公终端 · 提取通信授权", "pos":Vector3(27.21,1.454,-15.697),"duration":5.0,"required":true},
	"facility_cold":{"title":"医务冷链 · 校准温控探头", "pos":Vector3(-20.306,-2.857,-14.753),"duration":5.0,"required":true},
	"facility_inlet":{"title":"泵房进水阀 · 关闭隔离", "pos":Vector3(21.115,-7.057,-10.0),"duration":3.0,"required":true},
	"facility_outlet":{"title":"泵房泄压阀 · 排出滞留气体", "pos":Vector3(38.885,-7.057,-10.0),"duration":4.0,"required":true},
	"facility_dense":{"title":"密集库 · 核对封存目录", "pos":Vector3(-34.121,1.429,-8.733),"duration":6.0,"required":false},
	"facility_hub":{"title":"观察厅 · 校准监控基准", "pos":Vector3(0.,1.429,-1.22),"duration":5.0,"required":false}
}
const DEPENDENCIES={"relay_office":["facility_office"],"relay_ward":["facility_cold"],"relay_pump":["facility_inlet","facility_outlet"]}

func build():
	# A separate PackedScene keeps these installations editable without rebaking the floor.
	scene=game.world.find_child("FacilityTasks",true,false)
	if not scene:
		scene=load("res://scenes/facility_tasks.tscn").instantiate(); game.world.add_child(scene)
	panel=preload("res://scripts/pump_instruments.gd").new(); scene.add_child(panel)
	panel.install_breaker(game.world)
	game.world.targets.relay_pump["reach"]=2.35
	game.world.targets.relay_pump["front"]=game.world.terminals.relay_pump.global_basis.z
	var mounted={}
	for key in JOBS:
		var root=scene.get_node(key)
		var area=root.get_node("Interaction")
		game.world.targets[key]={"area":area,"position":area.global_position,"title":JOBS[key].title}
		if Terminal.TYPES.has(key):
			mounted[key]=game.world.targets[key]
			continue
		root.get_node("Label").font=game.world.font
		if key in VALVES:
			game.world.targets[key]["reach"]=2.15
			game.world.targets[key]["front"]=root.global_basis.z.normalized()
			panel.install_valve(root,key)
		else:
			preload("res://scripts/campaign/safe07_stations.gd").instrument(root,key)
			nameplate(root,key)
	game.world.terminals.merge(Terminal.install(mounted,game))

func nameplate(root: Node3D,key: String):
	var housing=root.get_node("Housing")
	if housing.has_node("Title"): return
	var label=root.get_node("Label")
	label.hide()
	Press.face(housing,label.position,Vector2(.646,.129),"lift/plant",Press.plant(HEADERS[key]),Basis.IDENTITY,.32).name="Title"
	# Keep the live lamp above the glass, clear of the sign and progress strip.
	root.get_node("Lamp").position=Vector3(.2,.191,.068)
	if key=="facility_office":
		Press.face(housing,Vector3(0,.035,.074),Vector2(.451,.222),"lift/meter",Rect2i(3,629,620,308),Basis.IDENTITY,.66)

func reset():
	game.state["facility_done"]={}
	game.state["facility_next"]={}
	game.state["pump_detents"]={}

# The host saves completed ratchet teeth only. A player can duck out or
# hand off at any click. Overlapping grips do not sum partial turns.
static func notch(state: Dictionary,key: String) -> int:
	if state.get("facility_done",{}).get(key,false): return TEETH
	return clampi(int(state.get("pump_detents",{}).get(key,0)),0,TEETH-1)

static func retained(state: Dictionary,key: String) -> float:
	return float(notch(state,key))*JOBS[key].duration/TEETH

func ready_for(key: String) -> bool:
	for required in DEPENDENCIES.get(key,[]):
		if not game.state.get("facility_done",{}).get(required,false): return false
	return true

func blocked_reason(key: String) -> String:
	if not game.state.get("power_done",false): return "先恢复主配电"
	if key=="facility_outlet" and not game.state.facility_done.get("facility_inlet",false): return "先关闭进水阀"
	return ""

func hold(p,key: String,delta: float) -> bool:
	if not JOBS.has(key): return false
	if not game._near(p,key): p.hold_progress=0; return true
	var s=game.state
	if s.facility_done.get(key,false): p.hold_progress=0; return true
	var reason=blocked_reason(key)
	if reason!="":
		p.hold_progress=0
		if s.elapsed>=s.facility_next.get(key,0):
			s.facility_next[key]=s.elapsed+3
			game.notify_player(p.peer_id,reason,3)
		return true
	if key in VALVES:
		var before=notch(s,key)
		p.hold_progress=maxf(p.hold_progress,retained(s,key))+delta
		var stop=floori(p.hold_progress*TEETH/JOBS[key].duration+.00001)
		if stop>before and stop<TEETH:
			if not s.has("pump_detents"): s["pump_detents"]={}
			s.pump_detents[key]=stop
			game.broadcast_sound("switch",game.world.targets[key].position)
	else: p.hold_progress+=delta
	if p.hold_progress+.00001<JOBS[key].duration: return true
	p.hold_progress=0
	s.facility_done[key]=true
	game.task_complete(JOBS[key].title,p.peer_id)
	if key in VALVES and s.has("pump_detents"): s.pump_detents.erase(key)
	game.broadcast_sound("power",game.world.targets[key].position)
	game.director.add_pressure(5)
	var reward=""
	if key=="facility_dense": s.remaining+=EXTRA_TIME; reward=" · 交接延长 %d 秒"%EXTRA_TIME
	if key=="facility_hub":
		s.clean_until=maxf(s.clean_until,s.elapsed+CLEAN_TIME)
		for ch in range(8): s.monitor_clean[ch]=s.elapsed+CLEAN_TIME
		reward=" · 监控线路净化 %d 秒"%CLEAN_TIME
	var found=preload("res://scripts/campaign/safe07_underprint.gd").evidence(game,key)
	if key=="facility_inlet": game.broadcast("进水已关。去 02 号阀泄压。",2.6)
	elif found: pass
	elif key=="facility_outlet": game.broadcast("压力归零。可以合闸了。",2.6)
	elif not reward.is_empty(): game.broadcast(JOBS[key].title+"完成"+reward,5)
	game.log_event("设施任务",key)
	return true

func _process(_delta):
	if game.state.is_empty() or not is_instance_valid(panel): return
	panel.breaker_pose(game,self)
	for key in JOBS:
		var done=game.state.get("facility_done",{}).get(key,false)
		var reason=blocked_reason(key)
		game.world.targets[key].title=JOBS[key].title+(" · 已完成" if done else " · "+reason if reason!="" else " · 按住 E")
		if Terminal.TYPES.has(key): continue
		var lamp=scene.get_node(key+"/Lamp")
		lamp.material_override=game.world.mats.emit if done else game.world.mats.red_emit

		var progress=retained(game.state,key)/JOBS[key].duration if key in VALVES else 1.0 if done else 0.0
		for p in game.players.values():
			if not p.captured and p.hold_key==key: progress=maxf(progress,p.hold_progress/JOBS[key].duration)
		if key in VALVES:
			panel.gauge_pose(key,progress,notch(game.state,key),done,reason)
			continue
		for side in ["Front","Back"]:
			var bar=scene.get_node(key+"/Progress"+side)
			bar.scale.x=maxf(.03,minf(1,progress))
			bar.material_override=game.world.mats.emit if done else game.world.mats.warm_emit
