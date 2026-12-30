extends Node3D

var world: Node3D
const RELAY_POS={
	"relay_office":Vector3(20.032,1.429,-27.703),
	"relay_ward":Vector3(27.297,-2.753,4.161),
	"relay_pump":Vector3(22.516,-6.923,10.703)
}
const RELAY_NAMES={"relay_office":"行政通信","relay_ward":"隔离区负压","relay_pump":"水务旁路"}
var ROUTE_POINTS: Array[Vector3]=[]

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
	for key in RELAY_POS:
		var done=world.game.state.get("wing_relays",{}).get(key,false)
		world.targets[key].title=RELAY_NAMES[key]+(" · 已恢复" if done else " · 先恢复主配电" if not world.game.state.get("power_done",false) else " · 先完成区域设施检修" if not world.game.facilities.ready_for(key) else " · 按住 E 重启")
