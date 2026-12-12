extends Node

var game
var scene: Node3D
const JOBS={
	"facility_office":{"title":"办公终端 · 提取通信授权", "pos":Vector3(-11,1.4,-33.7),"duration":5.0,"required":true},
	"facility_cold":{"title":"医务冷链 · 校准温控探头", "pos":Vector3(12.0,1.35,-34.5),"duration":5.0,"required":true},
	"facility_inlet":{"title":"泵房进水阀 · 关闭隔离", "pos":Vector3(3.4,1.3,-55.76),"duration":3.0,"required":true},
	"facility_outlet":{"title":"泵房泄压阀 · 排出滞留气体", "pos":Vector3(10.4,1.3,-55.76),"duration":4.0,"required":true},
	"facility_dense":{"title":"密集库 · 核对封存目录", "pos":Vector3(-11.3,1.4,-44.4),"duration":6.0,"required":false},
	"facility_hub":{"title":"观察厅 · 校准监控基准", "pos":Vector3(-4.6,1.3,-11.8),"duration":5.0,"required":false}
}
const DEPENDENCIES={"relay_office":["facility_office"],"relay_ward":["facility_cold"],"relay_pump":["facility_inlet","facility_outlet"]}

func build():
	# A separate PackedScene keeps these installations editable without rebaking the floor.
	scene=game.world.find_child("FacilityTasks",true,false)
	if not scene:
		scene=load("res://scenes/facility_tasks.tscn").instantiate(); game.world.add_child(scene)
	for key in JOBS:
		var root=scene.get_node(key)
		var area=root.get_node("Interaction")
		game.world.targets[key]={"area":area,"position":area.global_position,"title":JOBS[key].title}
		var label=root.get_node("Label")
		label.font=game.world.font
		if root.has_node("Wheel"):
			# Face the service aisle rather than trapping the player between
			# the two generators and the pipework behind them.
			var wheel=root.get_node("Wheel")
			wheel.scale=Vector3.ONE*1.42
			game.world.box(Vector3(.09,0,.026),Vector3(.045,.045,.04),game.world.mats.warm_emit,false,wheel)
			game.world.box(Vector3(0,.39,-.02),Vector3(.92,.21,.035),game.world.mats.black,false,root)
			label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
			label.position.z=.01
			label.pixel_size=.0034

func reset():
	game.state["facility_done"]={}
	game.state["facility_next"]={}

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
	if not game._near(p,key,4.6): p.hold_progress=0; return true
	var s=game.state
	if s.facility_done.get(key,false): p.hold_progress=0; return true
	var reason=blocked_reason(key)
	if reason!="":
		p.hold_progress=0
		if s.elapsed>=s.facility_next.get(key,0):
			s.facility_next[key]=s.elapsed+3
			game.notify_player(p.peer_id,reason,3)
		return true
	p.hold_progress+=delta
	if p.hold_progress<JOBS[key].duration: return true
	p.hold_progress=0
	s.facility_done[key]=true
	game.broadcast_sound("power",game.world.targets[key].position)
	game.director.add_pressure(5)
	var reward=""
	if key=="facility_dense": s.remaining+=60; reward=" · 交接延长 60 秒"
	if key=="facility_hub":
		s.clean_until=maxf(s.clean_until,s.elapsed+120)
		for ch in range(8): s.monitor_clean[ch]=s.elapsed+120
		reward=" · 监控线路净化 120 秒"
	game.broadcast(JOBS[key].title+"完成"+reward,5)
	game.log_event("设施任务",key)
	return true

func _process(_delta):
	if game.state.is_empty(): return
	for key in JOBS:
		var done=game.state.get("facility_done",{}).get(key,false)
		var reason=blocked_reason(key)
		game.world.targets[key].title=JOBS[key].title+(" · 已完成" if done else " · "+reason if reason!="" else " · 按住 E")
		var lamp=scene.get_node(key+"/Lamp")
		lamp.material_override=game.world.mats.emit if done else game.world.mats.red_emit

		var progress=1.0 if done else 0.0
		for p in game.players.values():
			if not p.captured and p.hold_key==key: progress=maxf(progress,p.hold_progress/JOBS[key].duration)
		for side in ["Front","Back"]:
			var bar=scene.get_node(key+"/Progress"+side)
			bar.scale.x=maxf(.03,minf(1,progress))
			bar.material_override=game.world.mats.emit if done else game.world.mats.warm_emit
		if scene.get_node(key).has_node("Wheel"):
			var wheel=scene.get_node(key+"/Wheel")
			wheel.rotation.z=(-1 if key=="facility_inlet" else 1)*TAU*progress
			wheel.get_node("Ring").material_override=game.world.mats.emit if done else game.world.mats.red_emit
