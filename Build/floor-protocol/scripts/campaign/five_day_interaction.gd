extends RefCounted
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
# Scenery can be read from across the room. Never grant the same reach to
# hands, peepholes, remote cameras, documents or timed mechanical work.
const SCENE_RANGE=7.5
const SCENE_DOT=.85 # about 32 degrees either side of the gaze
const SCENES=["D1-03/window","D1-05/bag","D1-05/refuse"]
## World facts complete from sight, movement and real door leaves. Choices
## still belong to the player; this adapter never decides whom to trust.
const OBSERVE={
	"D1-01/slip":1.2,
	"D1-03/window":1.0,"D1-05/bag":1.2,"D1-05/receipt":1.2,
	"D2-01/label":1.2,"D2-01/real_label":1.2,
	"D3-02/label":.73,
	"D5-02/indicator":1.2,
	"D5-05/inspect":1.5,"E-01/steps":.08
}
const OUTCOMES=["D1-01/close","D1-02/escape","D1-05/refuse","D1-05/map","D1-05/store",
	"D3-01/close","D3-02/lane","D3-02/door",
	"D4-02/windows","D4-02/cameras","D4-02/lure","D4-03/live","D4-04/bot","D4-04/outside","D4-04/distance","D4-04/signal","D4-04/repair","D4-04/close","D5-01/siege","D5-04/delay","D5-04/gather","D5-05/wait",
	"E-01/observe","E-01/bridge","E-02/board"]
const DOOR_ACTIONS=["D1-01/admit","D1-03/open","D2-01/open","D4-01/open"]
const PASSIVE=["E-02/train","D3-03/window","D1-03/isolate","D2-01/escape","D4-01/escape","D3-04/arrive","D2-02/admin","D2-02/voice","D2-02/leave","D2-03/empty","D3-06/breach","D3-06/chicken","D3-06/shutter","D4-04/clear",
	"D2-04/escape","D2-04/seventh","D3-06/seventh","D4-03/wake","D4-04/seventh",
	"D4-04/sweep_lower","D4-04/sweep_0","D4-04/sweep_1","D4-04/sweep_2"] # Their adapters own sight and sound evidence.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var observed={}
var last_event=""
var interval=0.0

func grip_exit_hint(view: Dictionary,peer: int,yaw: float) -> String:
	return grip_exit(view,peer,yaw).get("hint","")

func grip_exit(view: Dictionary,peer: int,yaw: float) -> Dictionary:
	var story: Dictionary=view.get("five_day",{})
	if story.get("event","")!="D1-02": return {}
	if not w or not w.invitation: return {}
	var grip: Dictionary=w.invitation.contact.presentation_state()
	if grip.get("contact_phase","")!="holding" or int(grip.get("grabbed",0))!=peer: return {}
	if not w.invitation.contact.presentation_identity_matches(peer,str(grip.get("grab_token",""))): return {}
	var unit=w.invitation.unit
	if not is_instance_valid(unit): return {}
	# The actual escape test uses the doorway's outward axis, not the S key.
	# Express that same axis in the player's horizontal movement frame.
	var local=unit.global_basis.x.rotated(Vector3.UP,-yaw)
	var action=("right" if local.x>0 else "left") if absf(local.x)>absf(local.z) else ("back" if local.z>0 else "forward")
	var direction={"forward":"向前","back":"后退","left":"向左","right":"向右"}[action]
	var cap=""
	var hint=direction+"移动，朝门外挣脱"
	for binding in InputMap.action_get_events(action):
		if binding is InputEventKey:
			var code=binding.keycode if binding.physical_keycode==0 else DisplayServer.keyboard_get_keycode_from_physical(binding.physical_keycode)
			if code!=0:
				cap=OS.get_keycode_string(code)
				hint="[ 按住 %s ] %s，朝门外挣脱"%[cap,direction]
				break
	return {"cap":cap,"direction":direction,"hint":hint,"towards":Vector2(local.x,local.z).normalized(),
		"fraction":clampf(float(grip.get("effort",0.))/w.invitation.FREE_SECONDS,0.,1.),"down":Input.is_action_pressed(action)}

func setup(world): _world=weakref(world); reset()
func reset(): observed.clear(); last_event=""; interval=0.0
func task_key(event: String,task: Dictionary) -> String: return event+"/"+str(task.id)
func spring_action(event: String,task: Dictionary) -> bool:
	return event=="D3-05" and (str(task.id).ends_with("_test") or task.id in Workflow.DOOR_KEYS)

func automatic(event: String,task: Dictionary,view: Dictionary={}) -> bool:
	if task.id=="watch": return true
	var key=task_key(event,task)
	if key=="D4-01/slit":
		var facts=w.c.public if view.is_empty() else view
		return facts.get("five_day",{}).get("world",{}).get("group_visit",{}).get("slit",false)
	return w.invitation.owns(event,str(task.id)) or key in PASSIVE or OBSERVE.has(key) or key in OUTCOMES or spring_action(event,task) or Workflow.inspection_seconds(w.c.public if view.is_empty() else view,str(task.id))>0
func door_action(event: String,task: Dictionary) -> bool: return task_key(event,task) in DOOR_ACTIONS

func primary(key: String) -> Dictionary:
	var event=str(w.c.public.five_day.event)
	for task in w.tasks_for(key):
		# The normal handle stays available while the work needs a closed leaf.
		if event=="D2-02" and task.id=="latch" and w.c.public.flags.get(w.laundry.BACK+"_open",false): continue
		if event=="D3-06" and task.id in ["glass","bolt"] and not night_repair_wait(key,task).is_empty(): continue
		if event=="D4-02" and task.id=="board_bath" and w.c.public.flags.get("bath_window_open",false): continue
		if event=="D4-02" and task.id=="board_latch" and w.c.public.flags.get("garden_door_left_open",false): continue
		if event=="D3-05" and str(task.id).ends_with("_fit") and w.reinforcement.needs_handle(str(task.id).get_slice("_",0)): continue
		if event=="D3-05" and task.id=="rest" and not Workflow.waiting_latch(w.c.public.five_day).is_empty(): continue
		if event=="D3-05" and task.id=="weakness" and w.c.public.flags.get("garden_door_left_open",false): continue
		if not automatic(event,task) and not door_action(event,task) and task.mode not in ["broadcast","ride"]:
			if event=="D5-02" and task.id=="lock" and w.c.public.five_day.world.get("underground",{}).get("locks",[]).size()==3:
				var confirm=task.duplicate()
				confirm.title="完成现场核对 · 转入午间检修准备"
				return confirm
			return task
	return {}

func looking(p,target: Node3D,scene: bool=false,subject: Node3D=null,range_limit: float=Reach.RANGE) -> bool:
	if not is_instance_valid(p) or not is_instance_valid(target) or p.downed or p.hidden or p.traversing: return false
	# The host receives this existing busy flag for remote menus/focus loss.
	# Checking only game.ui_block would let remote inspections finish in UI.
	if p.get("focus_blocked")==true: return false
	if p.local and w.c.game.ui_block: return false
	if not Reach.accessible(p,target,SCENE_RANGE if scene else range_limit): return false
	if target.has_meta("interaction_peers") and preload("res://scripts/campaign/physical_items.gd").aimed(p,target,range_limit): return true
	var eye=p.global_position+Reach.EYE_OFFSET
	var direction=target.global_position-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	# Up against the grille, looking through it at eye level and looking
	# down at the centre of the mesh are very different sightlines.
	if target.get_meta("campaign_target","")=="five_evac_steps":
		var face=target.global_position+Vector3(0,.22,.85)
		if forward.dot(eye.direction_to(face))>.94: return true
	# At the glass the bag can be well below the window centre. The shop
	# guard checks the actual ray through the pane in either case.
	if scene and is_instance_valid(subject) and forward.dot(eye.direction_to(subject.global_position))>SCENE_DOT: return true
	return forward.dot(direction.normalized())>(SCENE_DOT if scene else .94)

func ready_outcome(key: String) -> bool:
	var c=w.c
	match key:
		"D1-01/close","D1-02/escape","D1-05/store","D3-01/close":
			return closed("home_door")
		"D4-04/close":
			return w.reinforcement.DOORS.values().all(func(door): return closed(door))
		"D3-02/door": return closed(w.clinic.DOOR)
		"D3-02/lane": return c.model.data.five_day.world.get("clinic",{}).get("bed_clear",false)
		"D5-04/gather": return w.refuge.breach.resolved() and closed("bath_door")
		"D5-05/wait": return c.model.data.five_day.correction_published and not c.model.data.five_day.world.get("false_platform",{}).get("opened",false)
	return true

func closed(key: String) -> bool:
	return not w.c.model.flag(key+"_open") and _seated(key)

func _seated(key: String) -> bool:
	var pivot=w.c.door_pivot(key)
	if not is_instance_valid(pivot): return false
	if pivot.get_meta("door_motion","") in ["sliding","shutter"]: return float(pivot.get_meta("opening",1))<.025
	return absf(pivot.rotation.y-float(pivot.get_meta("closed_angle",0)))<.025

# Guests see the replicated target, but the leaf still has to finish moving.
func night_repair_wait(key: String,task: Dictionary) -> String:
	if w.c.public.flags.get(key+"_open",false): return w.Rules.field_action(w.c.public,task)
	return "" if _seated(key) else "等门合实再动手"

func examine(verb: String) -> String:
	var p=w.c.game.local_player
	return p.study.hint(p,verb) if is_instance_valid(p) else ""

# Only a pending, readable print may borrow the field click from E. Once
# examined, the same click belongs to pickup again.
func field_paper(key: String) -> Label3D:
	var delivery=w.delivery
	if key not in [delivery.PACKAGE,delivery.PICKUP,"five_medical_table"]: return null
	var p=w.c.game.local_player
	if p.study.phase>0. or p.study.held or not p.study.allowed(p): return null
	var f=w.c.public.five_day
	if key=="five_medical_table":
		if f.event=="D3-02" and is_instance_valid(w.clinic.fittings) and w.tasks_for(key).any(func(task): return task.id=="label") and looking(p,w.c.targets[key]):
			return w.clinic.fittings.clinic_card
		return null
	var ledger=f.get("delivery",{})
	if key==delivery.PACKAGE:
		if not ledger.get("visit",{}).get("examined",true) and delivery.seeing_label(p.peer_id,key,delivery.label): return delivery.label
	else:
		for row in ledger.get("orders",[]):
			if row.status!="station": continue
			if not row.get("station_examined",false) and delivery.seeing_label(p.peer_id,key,delivery.station_label): return delivery.station_label
			break
	return null

func hint(key: String) -> String:
	var event=str(w.c.public.five_day.event)
	for task in w.tasks_for(key):
		var name=task_key(event,task)
		if name in ["D3-06/glass","D3-06/bolt"]: return night_repair_wait(key,task)
		if Workflow.inspection_seconds(w.c.public,str(task.id))>0: return "靠近并看清门框" if event=="D3-05" else "靠近检查木板 · 没破就不用修"
		if event=="D4-04" and str(task.id).begins_with("sweep_"): return examine("按住细看")
		if name=="D3-02/label": return examine("按住看签收牌")
		if name=="D1-05/bag":
			var player=w.c.game.local_player
			if not is_instance_valid(player): return ""
			if not player.effective_flashlight(): return "用手电照向窗外"
			return examine("按住看袋子")
		if name=="D1-05/receipt":
			var roll=w.visitors.receipt
			if not is_instance_valid(roll) or not roll.visible or (is_instance_valid(roll.display) and roll.display.visible): return ""
			return "看小票"
		if spring_action(event,task): return "合实后自动落锁"
		if OBSERVE.has(name): return "靠近观察 · "+w.Rules.action_words(w.c.public,task)
	return ""

func tick(delta: float):
	var c=w.c
	if not c.game.authority or not w.enabled(): return
	var f=c.model.data.five_day; var event=str(f.event)
	if event!=last_event: observed.clear(); last_event=event
	interval+=delta
	if interval<.1: return
	var dt=minf(interval,.25); interval=0.0
	for task in w.Rules.tasks(c.model.data):
		var name=task_key(event,task)
		if task.id=="watch" or name in PASSIVE or w.invitation.owns(event,str(task.id)): continue
		if not automatic(event,task,c.model.data): continue
		if name in OUTCOMES and not ready_outcome(name): continue
		if spring_action(event,task): continue # Host spring, not an observation.
		var target=w.action_target(str(task.station))
		var scene=name in SCENES
		var reach=Reach.LOOK_RANGE if name=="E-01/steps" else Reach.RANGE
		for id in c.game.players:
			var source=name+"/"+str(c.member_tokens.get(id,""))
			var who=w.station_context(int(id),str(task.station),SCENE_RANGE if scene else reach)
			# A closed front door and actual isolation are the evidence. The
			# household need not stay within handle reach as the leaf settles.
			# Optical outcomes likewise use their own camera/session evidence.
			# After a full receiver receipt, staying behind a closed hatch is
			# observable without walking over to the handle that opens it.
			var stayed=name=="D5-05/wait" and f.done.has("correction")
			var front_sealed=name in ["D1-01/close","D1-02/escape","D1-05/store","D3-01/close"]
			if stayed or front_sealed or name in ["D1-05/map","D3-02/door","D4-01/slit","D4-02/windows","D4-02/cameras","D4-02/lure","D4-03/live","D4-04/bot","D4-04/outside","D4-04/distance","D4-04/signal","D4-04/close","D4-04/repair","D5-01/siege","D5-04/delay","D5-04/gather","E-01/observe"] or (name=="E-02/board" and w.evacuation.all_aboard()):
				var p=c.game.players[id]
				if not p.downed and not p.hidden and not p.traversing:
					who={"id":int(id),"online":c.game.players.keys(),"station":str(task.station),"all_here":name in ["E-02/board","D5-04/gather"],"token":c.member_tokens.get(id,"")}
			if who.is_empty() or not w.world_guard(event,str(task.id),who).is_empty(): observed.erase(source); continue
			var seconds=maxf(float(OBSERVE.get(name,0)),Workflow.inspection_seconds(c.model.data,str(task.id)))
			if seconds>0:
				var visible: bool
				if name in ["D1-01/slip","D2-01/label","D2-01/real_label"]: visible=w.visitors.peek.observing(int(id),name)
				elif name=="D1-05/bag": visible=looking(c.game.players[id],target,true,w.visitors.shop_sequence.evidence_bag())
				else: visible=looking(c.game.players[id],target,scene,null,reach)
				if not visible: observed.erase(source); continue
				observed[source]=float(observed.get(source,0))+dt
				if observed[source]<seconds: continue
			w.finish_task(event,str(task.id),who)
			return # Re-query after a transition; do not reuse the previous event.
