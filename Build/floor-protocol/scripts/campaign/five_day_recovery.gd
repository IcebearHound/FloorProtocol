extends RefCounted
## Physical repairs own material use; the final checklist grants no resources.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
const Trail=preload("res://scripts/campaign/water_stair.gd")
var trail
var work=preload("res://scripts/campaign/five_day_recovery_work.gd").new()

func setup(world):
	w=world; c=w.c; work.setup(self)
	trail=null
	for room in 3:
		var bed=c.targets[w.preparation.sleep.BEDS[room]]
		var at=bed.get_parent().to_global(bed.get_meta("approach",bed.position))-c.ORIGIN
		w.anchor("five_clear_room_"+str(room),"床边",at+Vector3.UP*.9,at)
	# Inspect the same living-room/stair area from its east aisle. The old
	# point projected onto the disconnected stair-side navigation polygon;
	# its ray also overlapped the household phone's interaction volume.
	w.anchor("five_clear_lower","客厅楼梯旁",preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",Vector3(-9.4,1.5,-23.4)),preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",Vector3(-9.4,.57,-23.8)))

func safe() -> bool:
	var keys=w.intrusion.members()
	if keys.is_empty(): return false
	for key in keys+w.lure.loss.members():
		var body=w.actors.get(key)
		if not is_instance_valid(body) or c.residential_space.inside_home(c,body.global_position) or body.position.distance_to(w.preparation.ALARM)<=w.preparation.ALARM_RADIUS: return false
	return true

func patch_needed(key: String) -> bool:
	return preload("res://scripts/campaign/five_day_workflow.gd").patch_needed(c.model.data,key)

func work_guard(task: String,id: int) -> String:
	var reason=guard(task)
	if not reason.is_empty() or task not in ["patch_back","patch_side"] or not patch_needed(task.trim_prefix("patch_")): return reason
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if not physical.held(c,id,"parts"): return "先从背包拿出一组维修材料。"
	var job=w.Rules.find_task(c.model.data,task)
	if not physical.aimed(c.game.players.get(id),w.action_target(job.station)): return "靠近破口，对准封板。"
	return ""

func guard(task: String) -> String:
	if task not in ["repair_shutter","repair_inner","patch_back","patch_side","sweep_lower","sweep_0","sweep_1","sweep_2","repair","cache","rest"]: return ""
	if not w.lure.loss.ended() or not safe(): return "还有威胁在附近，先退回房内关门。"
	for key in w.reinforcement.DOORS:
		if c.model.flag(w.reinforcement.DOORS[key]+"_open") or w.reinforcement.opening(key)>.025:
			var name={"front":"前门","back":"后门","shutter":"车库卷帘","inner":"车库通往屋内的小门"}.get(key,key)
			return name+"尚未合实。先在当前一侧关好这处入口，再检查和修复。"
	var requires=task.begins_with("repair_") or (task.begins_with("patch_") and patch_needed(task.trim_prefix("patch_")))
	if requires and int(c.model.data.supplies.get("parts",0))<1: return "需要维修材料，先从一楼卫生间储备取一组。"
	var f=c.model.data.five_day
	if task in ["repair","cache","rest"]:
		for key in ["shutter","inner"]:
			if f.get("doors",{}).get(key,{}).get("damage","")!="none" or not f.world.get("recovery",{}).get(key,false): return "两处被强行破开的门框尚未分别修复。"
		if patch_needed("back") or patch_needed("side"): return "还有破窗未封堵，先处理缺口。"
		if not f.done.has("sweep_lower") or not w.Rules.Work.checked_room(f): return "顺着楼梯的脚印，上楼查一间卧室。"
	if task=="rest":
		var storage=w.preparation.reserve.guard()
		if not storage.is_empty(): return storage
		if not w.preparation.sleep.ready(): return "等所有人都重新上床，再一起入睡。"
		for room in w.preparation.rooms():
			if absf(c.door_pivot(w.intrusion.DOORS[room]).rotation.y)>.03: return "先合实已入住卧室的门。"
		if 0 in w.preparation.rooms() and absf(c.door_pivot("bedroom_door").rotation.y)>.03: return "西卧室另一扇房门也需合实。"
	return ""

func effect(task: String):
	var f=c.model.data.five_day
	if not f.world.has("recovery"): f.world["recovery"]={}
	if task.begins_with("repair_"):
		var key=task.trim_prefix("repair_")
		if f.world.recovery.get(key,false): return
		c.model.spend("parts"); f.world.recovery[key]=true
		if not f.has("doors"): f["doors"]={}
		f.doors[key]={"reinforced":true,"damage":"none"}
		var door=f.world.get("reinforcement",{}).get("doors",{}).get(key,{})
		if not door.is_empty(): door.fitted=true; door.locked=true; door.tested=true; door.phase="repaired"
	elif task.begins_with("patch_"):
		var key=task.trim_prefix("patch_")
		if not patch_needed(key): return
		if not c.model.spend("parts"): return
		f.world.recovery[task]=true
		if key=="back":
			f.world.night.glass_fixed=true
			if f.get("doors",{}).has("back"): f.doors.back.damage="temporary_board"
		else: f.world.window.boarded=true; f.world.window.clean=true

func dialogue(task: String) -> String:
	if task=="repair_shutter": return "卷帘扣紧了。外面的脚步声没停。"
	if task=="repair_inner": return "插销终于推到底了。"
	if task.begins_with("patch_"): return "这扇窗封严了。"
	if task=="sweep_lower": return "我没动。湿脚印自己往上走了几级。"
	if task=="sweep_0": return "西卧室的电视没开。有人从里面擦过屏幕。"
	if task=="sweep_1": return "窗台是干的。水从床底下渗出来。"
	if task=="sweep_2": return "北卧室的枕头响了两声。上面只剩一块手机大小的湿印。"
	if task=="repair": return "脚印没了。去一楼看看箱子还在不在。"
	return ""

func visuals():
	var f=c.public.five_day
	var needed=f.event=="D4-04" and f.done.has("repair_shutter") and f.done.has("repair_inner")
	if needed and not is_instance_valid(trail):
		trail=Trail.new()
		trail.setup(w)
	for i in Trail.TASKS.size():
		var key=Trail.KEYS[i]
		if not is_instance_valid(c.targets.get(key)): continue
		var live=needed and w.Rules.available(c.public,w.Rules.find_task(c.public,Trail.TASKS[i]))
		c.targets[key].collision_layer=4 if live else 0
	if f.event=="D4-04": work.visuals()

func inputs(delta: float,held: Dictionary):
	work.inputs(delta,held)
	var f=c.model.data.five_day
	if f.event!="D4-04" or not is_instance_valid(trail): return
	# A held key is not a sighting. Preserve the original cooperative
	# half-search, but feed its clock only from a live, unobstructed eye.
	for id in held.keys():
		if held[id].task in Trail.TASKS: held.erase(id)
	for i in Trail.TASKS.size():
		var task=Trail.TASKS[i]
		if f.done.has(task): continue
		var target=c.targets[Trail.KEYS[i]]
		if target.collision_layer==0: continue
		var hold=f.holds.get(task,{})
		var owner=int(hold.get("actor",0))
		var observers=c.game.players.keys()
		if owner in observers:
			observers.erase(owner)
			observers.push_front(owner)
		for id in observers:
			if held.has(id): continue
			var p=c.game.players[id]
			if p.monitor or p.captured or p.lift_riding or p.revive_target!=0 or not w.interaction.looking(p,target): continue
			var who=w.request_context(id,Trail.KEYS[i])
			if who.is_empty() or not guard(task).is_empty(): continue
			if owner!=id:
				if owner>0: claim_work(f.event,task,who)
				if not w.Rules.start_hold(c.model,f.event,task,who).ok: continue
			who.task=task
			who.held=true
			held[id]=who
			break
func claim_work(event: String,task: String,who: Dictionary):
	work.claim(event,task,who)
	# A released or unreachable worker must not retain the only work slot.
	# Keep the same hold and physical assembly; final effects still spend once.
	if event!="D4-04" or not (task in ["patch_back","patch_side","sweep_lower","sweep_0","sweep_1","sweep_2"]) or not w: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{}); var id=int(who.get("id",0))
	var job=w.Rules.find_task(c.model.data,task)
	if f.event!=event or f.failed or job.is_empty() or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	if not work_guard(task,id).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id: return
	var input=w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-1))<=.3
	if live and not w.request_context(primary,station).is_empty() and work_guard(task,primary).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)
func finish_guard(task: String) -> String: return work.finish_guard(task)
