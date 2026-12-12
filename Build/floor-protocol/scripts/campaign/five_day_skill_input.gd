extends RefCounted
const Check=preload("res://scripts/campaign/five_day_skill_check.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var last_cue=""
var swallowed_space=false
var submitted_round=""

func setup(world): _world=weakref(world)
func reset(): last_cue=""; swallowed_space=false; submitted_round=""

func working(id: int,task: Dictionary) -> bool:
	var c=w.c; var p=c.game.players.get(id)
	if not c.active or c.paused or c.failure or not is_instance_valid(p) or p.downed or p.hidden or p.captured or p.traversing or p.inventory.busy(p): return false
	var key=w.physical_key(str(task.station))
	if p.local:
		if c.game.ui_block or c.panel.visible or not c.actions.talking.is_empty() or not c.game.pointer.gameplay() or not Input.is_physical_key_pressed(KEY_E) or c.presentation_aim()!=key: return false
	elif p.focus_blocked or not p.task_hold or p.task_target!=key: return false
	return w.interaction.looking(p,w.station_target(str(task.station)))

func local_state() -> Dictionary:
	if w==null or not w.enabled() or not w.c.active or w.hold_event!=str(w.c.public.five_day.event): return {}
	if not Check.selected(w.hold_event,w.local_hold): return {}
	var hold=w.c.public.five_day.holds.get(w.local_hold,{})
	if int(hold.get("actor",0))!=w.c.game.local_player.peer_id: return {}
	return hold.get("skill_check",{})

func view(task: Dictionary,hold: Dictionary) -> Dictionary:
	if not Check.selected(str(w.c.public.five_day.event),str(task.get("id",""))): return {}
	var s=hold.get("skill_check",{})
	if s.is_empty() or int(hold.get("actor",0))!=w.c.game.local_player.peer_id or s.phase in ["armed","passed"]: return {}
	var data=s.duplicate(true); data.running=working(w.c.game.local_player.peer_id,task)
	data.prediction=not w.c.game.authority; data.submitted=data.round==submitted_round
	return data

func input(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code!=KEY_SPACE or local_state().is_empty(): return false
	swallowed_space=event.pressed
	if event.pressed and not event.echo:
		var s=local_state(); var task=w.Rules.find_task(w.c.public,w.local_hold)
		if not task.is_empty() and working(w.c.game.local_player.peer_id,task) and s.phase in ["warning","active"] and s.round!=submitted_round:
			submitted_round=s.round
			w.c.request("five_skill_check",w.hold_event+"/"+w.local_hold+"/"+s.round,str(task.station))
	return true

func jump_blocked() -> bool:
	if swallowed_space:
		if Input.is_physical_key_pressed(KEY_SPACE): return true
		swallowed_space=false
	var s=local_state()
	return not s.is_empty() and s.phase not in ["passed"]

func request(id: int,value: String,station: String):
	if value.length()>160 or value.count("/")!=2: return
	var event=value.get_slice("/",0); var task_id=value.get_slice("/",1); var round_id=value.get_slice("/",2)
	var c=w.c; var task=w.Rules.find_task(c.model.data,task_id)
	if task.is_empty() or not Check.selected(event,task_id) or str(task.station)!=station: return
	var packet=w.inputs.get(id,{})
	if packet.get("event","")!=event or packet.get("task","")!=task_id or float(c.model.data.total_time)-float(packet.get("at",-1))>.3: return
	var who=w.request_context(id,station)
	if who.is_empty() or not working(id,task) or not w.Rules.guard(c.model,event,task_id,who).ok or not w.world_guard(event,task_id,who).is_empty(): return
	var hold=c.model.data.five_day.holds.get(task_id,{}); var s=hold.get("skill_check",{})
	if int(hold.get("actor",0))!=id or s.get("token","!")!=str(who.get("token","")): return
	if Check.press(hold,float(task.seconds),round_id).is_empty(): return
	w.commit()

func tick():
	var s=local_state()
	if s.is_empty(): return
	var task=w.Rules.find_task(w.c.public,w.local_hold)
	if task.is_empty() or not working(w.c.game.local_player.peer_id,task): return
	var cue=str(s.round)+"/"+str(s.phase)
	if cue==last_cue: return
	last_cue=cue
	if s.phase in ["warning","good","great","miss"]: w.c.game.sound.skill_check_sound(str(s.phase))
