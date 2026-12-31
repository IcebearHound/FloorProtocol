extends RefCounted
## A press reserves one sheet. Only a fresh held sample can commit time
## spent at that station. Drafts never enter a save, a wallet or a receipt.
const FieldInput=preload("res://scripts/field_mouse.gd")
const Arc=preload("res://scripts/campaign/arc_catalog.gd")
const PICKUPS=["D1-02/parcel","D4-02/pickup"]
const LIMIT=.44
const PERIOD=.09
const SECONDS=2.1
var jobs={}
var drafts={}
var poses={}
var local_station=""
var confirm: BaseButton
var pulse=0.

func reset():
	jobs.clear(); drafts.clear(); poses.clear()
	local_station=""; pulse=0.; confirm=null

func suspend():
	for id in jobs.keys(): stop(id)
	local_station=""; confirm=null; poses.clear()

func press(c,action: String,value: String,station: String):
	local_station=Arc.DESK if action==Arc.ACTION else station
	pulse=PERIOD
	c.request(action,value,station)

func lift(c):
	if local_station.is_empty(): return
	var station=local_station
	local_station=""; confirm=null
	c.request("paper_pen","up",station)

func start(c,id: int,action: String,value: String,station: String,serial: String,duration: float) -> bool:
	if jobs.has(id): return false
	var location=Arc.DESK if action==Arc.ACTION else station
	for task in jobs.values():
		if task.station==location:
			c.send_message(id,"同伴正在签这张单。")
			return false
	var token=str(c.member_tokens.get(id,""))
	if token.is_empty(): return false
	var sheet=[action,value,station,serial]
	var prior=drafts.get(token,{})
	var elapsed=float(prior.seconds) if prior.get("sheet",[])==sheet else 0.
	var task={"sheet":sheet,"token":token,"station":location,"duration":duration,
		"seconds":elapsed,"pending":0.,"submitting":false}
	jobs[id]=task
	poses[id]=["sale" if action==Arc.ACTION else value.get_slice(":",0),serial,elapsed/duration]
	return true

# Called only behind the original task, order and waybill guards. Re-enter
# the very same transaction on the final pulse (including the signer's wallet).
func authorize(c,id: int,action: String,value: String,station: String,serial: String) -> bool:
	if not jobs.has(id):
		start(c,id,action,value,station,serial,SECONDS)
		return false
	var task=jobs[id]
	return task.submitting and task.token==c.member_tokens.get(id,"") and task.sheet==[action,value,station,serial]

func stop(id: int,finished:=false):
	if not jobs.has(id): return
	var task=jobs[id]
	if finished: drafts.erase(task.token)
	elif task.seconds>0.: drafts[task.token]={"sheet":task.sheet,"seconds":task.seconds}
	jobs.erase(id); poses.erase(id)

func in_place(c,id: int) -> bool:
	var task=jobs[id]
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or task.token!=c.member_tokens.get(id,""): return false
	if p.captured or p.hidden or p.downed or p.traversing or p.revive_target!=0 or p.inventory.bag_open or p.lift_riding: return false
	if task.station=="register": return c.safe07.valid_signature(id)
	if task.station==Arc.DESK:
		var desk=c.targets.get(Arc.DESK)
		return is_instance_valid(desk) and c.Reach.accessible(p,desk)
	if not c.State.FiveDay.active(c.model.data): return false
	if task.station=="parcel_desk":
		var f=c.model.data.five_day
		return task.sheet[1].get_slice("/",0)==f.event and not f.done.has(task.sheet[1].get_slice("/",1)) and c.Reach.accessible(p,c.five_day.action_target(task.station),c.Reach.RANGE)
	return c.five_day.delivery.reachable(id,task.station)

func sample(c,id: int,command: String,station: String):
	if not jobs.has(id) or jobs[id].station!=station: return
	if command!="down" or c.paused or c.failure or not in_place(c,id):
		stop(id); return
	var task=jobs[id]
	task.seconds=minf(task.duration,task.seconds+task.pending)
	task.pending=0.
	poses[id][2]=task.seconds/task.duration
	if task.seconds<task.duration or station=="register": return
	task.submitting=true
	poses.erase(id) # The receipt snapshot must not also show a writing hand.
	c.perform(id,task.sheet[0],task.sheet[1],task.sheet[2])
	stop(id,true)

func tick(c,delta: float):
	if c.game.authority:
		for id in jobs.keys():
			var task=jobs[id]
			task.pending+=delta
			if task.pending>LIMIT or not in_place(c,id): stop(id)
	if local_station.is_empty(): return
	var held=false
	if local_station==Arc.DESK:
		held=is_instance_valid(confirm) and confirm.is_visible_in_tree() and c.game.pointer.owns_focus()
	else:
		held=FieldInput.held(KEY_E) and not c.game.ui_block and not c.panel.visible and c.game.pointer.gameplay() and c.aim()==local_station
	pulse-=delta
	if not held:
		lift(c)
	elif pulse<=0.:
		pulse=PERIOD
		c.request("paper_pen","down",local_station)
