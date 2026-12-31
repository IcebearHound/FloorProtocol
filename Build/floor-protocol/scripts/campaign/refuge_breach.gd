extends RefCounted
## The standoff is a live encounter, not another branch of the broadcast.
## Only the threshold checkpoint and the outcome persist. Hands, positions
## on the ladder and input receipts are scoped to this host and this take.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const Swing=preload("res://scripts/campaign/door_swing.gd")
const ACTION="five_breach"
const RESULTS=["held","escaped","split"]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var live={}
var grace=0.
var operators={} # Identity is host-only, never part of a motion snapshot.
var film=preload("res://scripts/campaign/breach_scene.gd").new()
var crew=preload("res://scripts/campaign/breach_crew.gd").new()
var clock=0.
var last_server=-100.
var last_take=0

func setup(world):
	_world=weakref(world); c=world.c
	film.setup(self); crew.setup(self)

func restore():
	crew.restore(); film.restore()
	operators.clear()
	live={}; grace=0.; last_server=-100.; last_take=0

func state() -> Dictionary:
	return w.refuge.state()

func snapshot() -> Dictionary:
	if not live.is_empty(): return live
	return {"grace":grace} if grace>0. else {}

func view() -> Dictionary:
	if not is_instance_valid(c) or c.public.get("five_day",{}).get("event","")!="D5-04": return {}
	return snapshot() if c.game.authority else c.public.get("bath_assault",{})

func running() -> bool: return Beat.active(view())
func blocks(action: String) -> bool:
	return not live.is_empty() and action not in [ACTION,"pause_vote","menu","save","leave","retry","close"]

func drive_leaf(pivot: Node3D,key: String) -> bool:
	var s=view()
	if not Beat.active(s): return false
	var time=s.time if c.game.authority or last_take!=s.take else clock
	# The cinematic only swings the exterior leaf when every player is in
	# the other room. The latched inner door flexes, never becomes walkable.
	if key=="home_door":
		pivot.rotation.y=film.plan.hinge(s,time)
	else:
		pivot.rotation.y=film.plan.inner(s,time)
	return true
func fixed(id: int) -> bool: return Beat.fixed(live,id)
func resolved() -> bool: return state().get("breach","") in RESULTS
func owns(key: String) -> bool: return not live.is_empty() and live.actor==key

func all_in() -> bool:
	if c.game.players.is_empty(): return false
	for id in c.game.players:
		if id!=1 and not c.ready_peers.has(id): return false
		var p=c.game.players[id]
		if not is_instance_valid(p) or p.downed or p.hidden or p.captured or p.traversing or p.lift_riding or p.restrained(): return false
		if not c.Layout.in_bathroom(c,p.global_position) or not c.furniture.session(id).is_empty(): return false
		if p.local and c.game.ui_block: return false
		if p.focus_blocked or p.perch.active(): return false
	return true

func gather(dt: float):
	var f=c.model.data.five_day
	if resolved() or not f.done.has("delay") or not f.done.has("cache") or not all_in() or not w.preparation.reserve.guard().is_empty():
		grace=0.
		return
	var resume=state().get("breach","")=="threshold"
	# Only a live installation may postpone the cut. Interrupted holds
	# retain progress, but an abandoned bar cannot stall the whole party.
	for attempt in w.inputs.values():
		if attempt.get("task","")=="bar":
			grace=0.
			return
	if c.model.flag("bath_door_open"):
		var fitting=w.underground.brace
		var wait=12. if fitting.available(f) or fitting.state().get("mode","")=="carried" else 3.
		grace=minf(wait,grace-dt) if grace>0. else wait
		if grace<=0.:
			w.set_door("bath_door",false)
			c.sync_state()
		return
	grace=0.
	if not w.interaction.closed("bath_door"): return
	var actor=attacker(f.world.actors)
	if f.world.actors.has(state().get("intruder","")): actor=state().intruder
	if actor.is_empty(): return # the authored street deployment may still be pending
	start(actor,resume)

func attacker(actors: Dictionary) -> String:
	var result=""
	var distance=INF
	var at=c.Layout.home_point(c,"Visitor")-c.ORIGIN
	for key in actors:
		if not w.siege.owns(key): continue
		var row=actors[key]
		if row.phase!="siege_wait" or row.has("door_hunt") or row.has("hunt_post") or row.chasing: continue
		var pos=Vector3(row.position[0],row.position[1],row.position[2])
		var gap=pos.distance_squared_to(at)
		if row.get("refuge_inside",false) or gap>=distance: continue
		distance=gap; result=key
	return result

func start(actor: String,resume: bool):
	var s=state()
	var door=s.doors.front
	var opened=door.breached or c.model.flag("home_door_open")
	operators.clear()
	var at=0. if resume else -Beat.FILM
	live={"phase":"brace" if resume else "film","time":at,"changed":at,"take":randi_range(1,99999999),
		"actor":actor,"opened":opened,"integrity":100.,"counter":randi_range(0,2),"wave":0,"previous":{},
		"picks":{},"held":{},"runners":{},"covered":0,"exposed":0}
	s.intruder=actor
	c.model.data.flags.five_bath_locked=true
	w.inputs.clear(); w.clear_hold_attempt()
	c.model.data.five_day.holds.erase("bar")
	var bar=w.underground.brace.state()
	if bar.get("mode","")=="carried":
		bar.mode="ready"; bar.holder=0; bar.token=""
	var body=w.actor_node(actor,c.model.data.five_day.world.actors[actor])
	body.pursuit.reset()
	film.bind_actor(body,live)
	live.angle=float(c.model.data.flags.get("home_door_angle",PI*.5)) if opened else Swing.opening_angle(c.door_pivot("home_door"),c.targets.home_door,c.Layout.home_point(c,"Visitor"))
	if absf(live.angle)<.1: live.angle=Swing.opening_angle(c.door_pivot("home_door"),c.targets.home_door,c.Layout.home_point(c,"Visitor"))
	if opened: break_front()
	if resume: c.sync_state()
	else:
		c.remember_members(false)
		w.commit()

func break_front():
	var s=state()
	var door=s.doors.front
	door.breached=true; door.strength=0.; door.charge=0.; door.fraction=0.
	door.erase("pressed_by"); door.erase("washer"); door.erase("reply_at")
	s.repelled.erase("siege_0")
	w.set_door("home_door",true)
	c.model.data.flags.home_door_angle=live.angle

func change(phase: String):
	live.phase=phase; live.changed=live.time

func threshold():
	live.time=0.
	change("brace")
	state().breach="threshold"
	c.remember_members(false)
	c.model._checkpoint()
	w.commit()

func leave(id: int):
	operators.erase(id)
	if live.is_empty(): return
	for group in [live.held,live.runners,live.picks,live.previous]: group.erase(id)
	crew.release_id(id)

func prune_operators():
	for id in operators.keys():
		var p=c.game.players.get(id)
		if not is_instance_valid(p) or operators[id]!=c.member_tokens.get(id,"!") or p.downed or p.hidden or p.captured or p.restrained() or (id!=1 and not c.ready_peers.has(id)):
			leave(id)

func pose(p) -> bool:
	if not is_instance_valid(c): return false
	var s=view()
	if not Beat.fixed(s,p.peer_id) or c.failure:
		crew.release(p)
		return false
	return crew.pose(p,s,s.time if c.game.authority or last_take!=s.take else clock)

func request(id: int,value: String,stamp: String):
	if live.is_empty() or live.phase not in ["brace","last"] or not c.game.players.has(id): return
	if stamp!=Beat.stamp(live,value) or c.paused or c.failure or (id!=1 and not c.ready_peers.has(id)): return
	var token=c.member_tokens.get(id,"")
	if token.is_empty(): return
	if operators.has(id) and operators[id]!=token: leave(id)
	if live.runners.has(id): return
	var p=c.game.players[id]
	if p.downed or p.hidden or p.traversing or p.captured or p.restrained() or p.focus_blocked or p.perch.active() or not c.Layout.in_bathroom(c,p.global_position): return
	if value=="release":
		if not live.held.has(id): return
		live.held.erase(id)
		if live.picks.has(id): live.picks[id]="released"
	elif value=="brace":
		if live.phase!="brace" or live.held.has(id) or crew.distance(p,crew.door)>crew.REACH: return
		crew.brace(p,live)
	elif value=="run":
		if live.held.has(id) or crew.distance(p,crew.center)>crew.RIM: return
		crew.descend(p,live)
	elif not Beat.strike(live,id,value): return
	operators[id]=token
	c.sync_state(false)

func input(event: InputEvent) -> bool:
	var s=view()
	if not Beat.active(s) or c.failure or c.paused or c.game.ui_block or not is_instance_valid(c.game.local_player) or not c.game.pointer.gameplay(): return false
	if event.is_action_pressed("pause") or event.is_action_pressed("fullscreen"): return false
	if event is InputEventMouseMotion: return Beat.fixed(s,c.game.local_player.peer_id)
	if event is InputEventMouseButton: return true
	if not event is InputEventKey: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_ESCAPE: return false
	if not event.pressed or event.echo or s.phase not in ["brace","last"]: return true
	var p=c.game.local_player
	var id=p.peer_id
	if s.runners.has(id): return true
	var command=""
	if key==KEY_E:
		command="release" if s.held.has(id) else crew.station(p,s)
	elif s.held.has(id):
		match key:
			KEY_A,KEY_LEFT: command="A"
			KEY_W,KEY_UP: command="W"
			KEY_D,KEY_RIGHT: command="D"
	if not command.is_empty():
		c.request(ACTION,command,Beat.stamp(s,command))
	return true

func tick(delta: float):
	if c.model.data.five_day.event!="D5-04":
		if not live.is_empty(): restore()
		return
	var dt=clampf(delta,0.,.125)
	if live.is_empty():
		gather(dt)
		return
	var s=live
	var previous=float(s.time)
	s.time+=dt
	film.advance_actor(s)
	prune_operators()
	var changed=false
	match s.phase:
		"film":
			if not s.opened:
				for knock in Beat.KNOCKS:
					if previous<knock and s.time>=knock:
						state().doors.front.hit_at=c.model.data.total_time
						if knock==Beat.SNAP: break_front()
						changed=true
			if s.time>=0.: threshold(); return
		"brace","last":
			var team=w.hatch_struggle.participants()
			if team.is_empty(): return
			# Reaching the rim and pressing E is the player's deadline. The
			# queue on the same ladder is choreography, not time they can control.
			var all_at_rim=s.runners.size()==team.size()
			# Even a quick escape hears the first blow from under the lid.
			if all_at_rim and crew.below(s) and s.time>=Beat.STRIKES[0]+.19:
				change("quiet"); changed=true
			elif s.phase=="last":
				if not all_at_rim and s.time-s.changed>=Beat.LAST_CHANCE:
					change("lost"); changed=true
			elif s.time>=Beat.STRIKES[s.wave]+Beat.GRACE:
				Beat.resolve(s,team)
				if s.integrity<=0.:
					s.held.clear()
					change("last")
				elif s.wave==Beat.STRIKES.size():
					change("quiet")
				changed=true
		"lost":
			if s.time-s.changed>=1.05:
				w.Rules.fail(c.model,"内门被撞开了。白圈碰到金圈时一起发力，或趁门没开跑到活地板。","breach")
				w.commit()
				return
		"quiet":
			if crew.returned(s):
				complete()
				return
	if changed: c.sync_state(s.phase=="film" and previous<Beat.SNAP and s.time>=Beat.SNAP)

func complete():
	var s=live
	var outcome="held" if s.runners.is_empty() else "escaped" if s.runners.size()==w.hatch_struggle.participants().size() else "split"
	var pressure=state()
	pressure.breach=outcome
	pressure.erase("intruder")
	var text="门闩撑住了。" if outcome=="held" else "躲在梯子上，等脚步远了才爬回来。" if outcome=="escaped" else "有人撑着门，有人先下了梯子。现在人都回来了。"
	c.model.record_activity("卫生间内门",text,0)
	crew.restore()
	film.restore()
	operators.clear()
	live={}
	c.remember_members(false)
	c.sync_state()
	# The ordinary gather outcome now rechecks real occupants, stock and
	# the closed leaf before it can start the broadcast or its clock.

func present(delta: float):
	var s=view()
	if not Beat.active(s):
		if film.take!=0 or not crew.poses.is_empty():
			crew.restore(); film.restore()
		return
	# A guest may be looking at the phone when the host shuts the door.
	# Relinquish that voluntary view, never a pause or system-level sheet.
	if last_take!=s.take and not c.failure and not c.paused and c.panel.visible and c.modal_key in ["handbook","five_lower_stock","five_archive"]:
		c.close_panel()
	if c.failure or c.paused or c.game.ui_block or c.game.solo_clock_held():
		film.suspend()
		return
	# Smooth the remote ten-Hz clock, never allow it to run off on a stall.
	if c.game.authority or last_take!=s.take or absf(clock-s.time)>.24:
		clock=s.time
	elif last_server!=s.time:
		clock=maxf(clock,s.time)
	else: clock=minf(clock+delta,s.time+.12)
	if s.phase=="film": clock=minf(-.001,clock)
	last_server=s.time; last_take=s.take
	film.present(s,clock,delta)
	crew.present(s,clock,delta)
