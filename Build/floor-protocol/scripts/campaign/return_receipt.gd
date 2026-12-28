extends RefCounted
## A counterfeit rider's feet stay on the landing. His refrigerated box
## prints the hand that will sign for you. Opening the door starts the feed;
## interrupting the line breaks it, even during the final wind-up.
const RANGE=6.5
const KEY="fake_courier"
var line={}
var owner
var stage
var paper=0.

func reset():
	line={}
	owner=null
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

static func addressed(c,body,p) -> bool:
	if not body.pursuit.exposed(p) or body.global_position.distance_to(p.global_position)>RANGE: return false
	if absf(p.global_position.y-body.global_position.y)>1.15: return false
	return c.game.clear_line(body.global_position+Vector3.UP*1.19,hand(p))

static func recipient(c,body,state: Dictionary):
	if not c.model.flag("home_door_open"): return null
	if not body.pursuit.swing.is_empty():
		var locked=c.game.players.get(body.pursuit.swing.id)
		return locked if addressed(c,body,locked) else null
	var first=c.game.players.get(state.target)
	if addressed(c,body,first): return first
	var nearest=null
	var closest=INF
	for p in c.game.players.values():
		if not addressed(c,body,p): continue
		var distance=p.global_position.distance_squared_to(body.global_position)
		if distance<closest:
			closest=distance
			nearest=p
	return nearest

func print_label(w,body,state: Dictionary,delta: float):
	var c=w.c
	var now=float(c.model.data.total_time)
	var dt=minf(delta,.1)
	body.pursuit.stop(body)
	var p=recipient(c,body,state) if now-float(state.hit_at)>.94 else null
	if not is_instance_valid(p):
		owner=null
		paper=move_toward(paper,0.,dt*11.)
		if not line.is_empty():
			line.paid=paper
			line.id=0
		if paper<=0. or not c.model.flag("home_door_open"):
			line={}
			paper=0.
		return
	if owner!=p:
		owner=p
		paper=0.
		state.target=p.peer_id
	var diff=p.global_position-body.global_position
	if body.pursuit.swing.is_empty() and diff.length_squared()>.04: body.rotation.y=atan2(diff.x,diff.z)
	var distance=diff.length()
	if now>=state.until: paper=move_toward(paper,distance,dt*(2.66+.49*sin(now*11.3)))
	line={"paid":paper,"id":p.peer_id,"end":hand(p)}
	if now>=state.until and paper>=distance-.14:
		body.pursuit.present_target(c,body,p,RANGE,22)

static func guide(f) -> Array:
	if not active(f): return []
	return ["代签","快递员一步也没动。","退回屋内，关前门夹断面单"]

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
