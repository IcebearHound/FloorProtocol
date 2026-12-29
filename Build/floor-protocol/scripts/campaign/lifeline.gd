extends RefCounted
## Both chapters share the same fixed-step clock. Incapacitation (downed)
## remains set at zero so a spectator cannot use an older interaction path.
const WINDOW=120.0
const RELEASE=1.5
const RECALL=-2
const COMPRESS=-3
const COMPRESS_TIME=8.
const DETENTS=8
var releasing=false
var pulse=0.
var consent={}
var sequence=0

static func snapshot(p) -> Array:
	return [p.rescue_left,p.release_progress,p.recall_dials] if p.downed or not p.recall_dials.is_empty() else []

static func apply(p,row: Array):
	p.rescue_left=float(row[0]) if row.size()==3 else WINDOW
	p.release_progress=float(row[1]) if row.size()==3 else 0.
	p.recall_dials=row[2] if row.size()==3 else []

func clear():
	releasing=false; pulse=0.; consent.clear()

func give_up(v,id: int,held: bool):
	var c=v.c; var p=c.game.players.get(id)
	if not p or not c.game.authority or c.game.phase!="playing": return
	if not held or not p.downed or p.fully_dead() or c.failure or c.paused:
		consent.erase(id); p.release_progress=0.; return
	consent[id]=0.

func drive(v,p,delta: float):
	if not releasing: return
	var c=v.c
	if not is_instance_valid(p) or not p.downed or p.fully_dead() or c.game.ui_block or c.paused or c.failure or not c.game.pointer.owns_focus() or not Input.is_action_pressed("lure_item"):
		releasing=false
		if is_instance_valid(p) and p.downed and not p.fully_dead(): c.request("release_life","0")
		return
	pulse-=delta
	if pulse<=0.:
		pulse=.10; c.request("release_life","1")

func tick(v,delta: float):
	var c=v.c
	var expired=false
	for id in c.game.players:
		var p=c.game.players[id]
		if not p.downed or p.fully_dead(): continue
		if consent.has(id):
			consent[id]+=delta
			if consent[id]>.36: give_up(v,id,false)
			else: p.release_progress=minf(1.,p.release_progress+delta/RELEASE)
		p.rescue_left=0. if p.release_progress>=.99999 else maxf(0.,p.rescue_left-delta)
		if p.rescue_left<.00001:
			p.rescue_left=0.; p.release_progress=0.; consent.erase(id)
			var helper=v.caller(p)
			if helper: v.cancel(helper.peer_id)
			expired=true
		# Update the same token even when a save is made between second marks.
		v.remember(p)
	if expired:
		v.save_vital_change()
		if c.active: c.sync_state()

func input(v,p,event: InputEvent) -> bool:
	if p.downed and event.is_action("lure_item"):
		if not p.fully_dead() and event.is_action_pressed("lure_item"):
			releasing=true; pulse=0.
		if event.is_action_released("lure_item"):
			releasing=false; v.c.request("release_life","0")
		return true
	if p.recall_dials.is_empty(): return false
	var code=event.physical_keycode if event is InputEventKey and event.physical_keycode else event.keycode if event is InputEventKey else 0
	var step=""
	if event.is_action_pressed("left") or (code==KEY_LEFT and event.pressed and not event.echo): step="-"
	elif event.is_action_pressed("right") or (code==KEY_RIGHT and event.pressed and not event.echo): step="+"
	elif event.is_action_pressed("interact"): step="lock"
	elif event.is_action_pressed("badge"): step="stop"
	if not step.is_empty(): v.c.request("recall",str(p.revive_target),"%d:%s"%[p.recall_dials[5],step])
	return not event.is_action("pause") and not event.is_action("fullscreen") and code!=KEY_F1

# No solved puzzle or dial positions travel from the client. A helper may
# turn just the live ring, in contact, for this particular rescue only.
func tune(v,id: int,patient_id: int,command: String):
	var c=v.c
	if not c.game.authority or c.game.phase!="playing" or c.paused or c.failure: return
	var p=c.game.players.get(id); var patient=c.game.players.get(patient_id)
	if not p or not patient or not patient.fully_dead() or not v.can_reach(p,patient): return
	if command=="start":
		if p.revive_target or v.caller(patient): return
		sequence+=1
		p.recall_dials=[randi_range(1,3),randi_range(5,7),randi_range(1,7),0,0,sequence]
		p.revive_target=patient_id; p.revive_echo=RECALL; p.revive_progress=0.
		v.attempts[id]={"target":patient_id,"tuning":true,"age":0.}
		return
	var rings=p.recall_dials
	if p.revive_target!=patient_id or rings.is_empty() or not v.attempts.has(id): return
	var key=command.split(":",false)
	if key.size()!=2 or key[0]!=str(rings[5]): return
	var i=int(rings[3])
	match key[1]:
		"stop": v.cancel(id); return
		"+","-": rings[i]=posmod(rings[i]+(1 if key[1]=="+" else -1),DETENTS)
		"lock":
			if rings[i]!=0:
				rings[4]+=1
			else:
				rings[3]+=1; p.revive_progress=float(rings[3])/3.
				if rings[3]==3:
					patient.health=v.REVIVE_HEALTH
					v.recover(id,patient)
					return
		_: return
	v.attempts[id].age=0.
