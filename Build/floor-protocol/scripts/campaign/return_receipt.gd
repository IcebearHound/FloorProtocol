extends RefCounted
## The waybill lashes out with the initial strike, then tears free.
## Pursuit, damage and target selection belong to the door encounter.
const KEY="fake_courier"
var line={}
var stage
var paper=0.

func reset():
	line={}
	paper=0.
	retire()

func retire():
	if is_instance_valid(stage):
		stage.hide()
		stage.queue_free()
	stage=null

static func active(f) -> bool:
	if f.event!="D2-01" or f.get("failed",false): return false
	var state=f.world.get("actors",{}).get(KEY,{})
	return state.get("printing",false) and state.get("chasing",false)

static func hand(p) -> Vector3:
	return p.global_position+Vector3.UP*(.95 if p.crouching else 1.42)

func print_label(w,body,state: Dictionary,delta: float):
	var c=w.c; var p=c.game.players.get(int(state.target))
	var left=float(state.until)-float(c.model.data.total_time)
	if left<=.4 or not is_instance_valid(p) or p.hidden or not c.model.flag("home_door_open"):
		line={}; paper=0.; return
	var distance=body.global_position.distance_to(p.global_position)
	paper=move_toward(paper,distance if left>.78 else 0.,delta*13.)
	line={"paid":paper,"id":p.peer_id if left>.78 else 0,"end":hand(p)}

func present(w,row: Dictionary,dt: float):
	var body=w.actors.get(KEY)
	if row.is_empty() or not is_instance_valid(body) or not active(w.c.public.five_day):
		if is_instance_valid(stage): retire()
		return
	if not is_instance_valid(stage):
		stage=preload("res://scripts/campaign/paper_tendon.gd").new()
		w.root.add_child(stage)
		stage.assemble()
	stage.follow(w,body,row,dt)
