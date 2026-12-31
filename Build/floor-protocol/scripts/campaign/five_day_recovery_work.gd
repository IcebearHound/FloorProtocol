extends RefCounted
## Actual damaged rail clamps and latch pieces drive these repairs. Every
## rejected actor is removed before the common hold tick can add any time.
const Items=preload("res://scripts/campaign/physical_items.gd")
const TASKS={"repair_shutter":"shutter","repair_inner":"inner"}
const STATIONS={"shutter":"garage_shutter","inner":"garage_inner"}
const STEP_SECONDS=2.0
const STEPS=2
const TOTAL_SECONDS=4.0
const Space=preload("res://scripts/campaign/campaign_space.gd")
var _recovery: WeakRef
var recovery:
	get: return _recovery.get_ref() if _recovery else null
var c
var clamps=[]
var latch={}

func setup(owner):
	_recovery=weakref(owner); c=owner.c; clamps=[]; latch={}
	for node in owner.w.reinforcement.hardware.get("shutter",[]):
		var arm=node.get_node_or_null("StopArm"); var shoe=node.get_node_or_null("RubberShoe")
		if not is_instance_valid(arm) or not is_instance_valid(shoe): continue
		clamps.append({"node":weakref(node),"arm":weakref(arm),"shoe":weakref(shoe),"arm_rest":arm.transform,"shoe_rest":shoe.transform})
	var nodes=owner.w.reinforcement.hardware.get("inner",[])
	if not nodes.is_empty() and is_instance_valid(nodes[0]):
		var node=nodes[0]; var names=["LatchBase","BarSeat-0_065","BarSeat0_065","SlidingPin","ReleaseHandle"]
		for title in names:
			var child=node.get_node_or_null(title)
			if not is_instance_valid(child): latch.clear(); break
			latch[title]={"node":weakref(child),"rest":child.transform}

func owns(task: String) -> bool: return TASKS.has(task)

func blocked(task: String) -> String:
	var p=c.game.local_player
	var doors=recovery.w.reinforcement.DOORS
	for frame in doors:
		if c.public.flags.get(doors[frame]+"_open",false) or recovery.w.reinforcement.opening(frame)>.025:
			return "维修前先"+recovery.w.Rules.Work.CLOSE[frame]
	if int(Items.owned(c.public,p.peer_id).get("parts",0))<1:
		var goods=c.public.five_day.world.get("reserve",{}).get("goods",{})
		if int(goods.get("parts",0))<1:
			var source=Items.custody_hint(c.public,p.peer_id,"parts","维修材料")
			if not source.is_empty(): return source
		return ("修卷帘" if task=="repair_shutter" else "修内门")+"需材料 ×1 · 一楼卫生间取"
	return ""

func repair_action(task: String) -> String:
	var step=int(c.public.five_day.world.get("recovery",{}).get("work",{}).get(TASKS[task],{}).get("stage",0))
	var verb=("扣紧右轨夹" if step==0 else "扣紧左轨夹") if task=="repair_shutter" else ("固定内门锁座" if step==0 else "推入内门插销")
	return verb+" · 维修材料 ×1"

func prepare(task: String) -> bool:
	var reason=blocked(task)
	if not reason.is_empty():
		c.message(reason,2.,"activity")
		return false
	var p=c.game.local_player
	if p.inventory.equipped!="parts": c.campaign_inventory.equip("parts")
	return true

func state(key: String) -> Dictionary:
	var f=c.model.data.five_day
	if not f.world.has("recovery"): f.world["recovery"]={}
	var restored=f.world.recovery
	if not restored.has("work"): restored["work"]={}
	if not restored.work.has(key):
		# Old saves already completed these tasks; never replace their result
		# with another repair or charge the same materials again.
		var done=restored.get(key,false) or f.done.has("repair_"+key)
		restored.work[key]={"stage":STEPS if done else 0,"elapsed":0.0,"actor":0}
	return restored.work[key]

func complete(task: String) -> bool:
	if not owns(task): return true
	var key=TASKS[task]; var f=c.model.data.five_day
	return f.done.has(task) or f.world.get("recovery",{}).get(key,false) or int(state(key).stage)>=STEPS

func geometry_ready(key: String) -> bool:
	if not is_instance_valid(c.door_pivot(recovery.w.reinforcement.DOORS[key])): return false
	if recovery.w.reinforcement.bolts.get(key,[]).size()<4: return false
	if key=="shutter":
		if clamps.size()!=STEPS: return false
		for row in clamps:
			if not is_instance_valid(row.node.get_ref()) or not is_instance_valid(row.arm.get_ref()) or not is_instance_valid(row.shoe.get_ref()): return false
		return true
	if latch.size()!=5: return false
	for row in latch.values():
		if not is_instance_valid(row.node.get_ref()): return false
	return true

func eligible(id: int,task: String) -> bool:
	if not owns(task) or c.model.data.five_day.event!="D4-04": return false
	var key=TASKS[task]; var p=c.game.players.get(id); var target=recovery.w.action_target(STATIONS[key])
	if not geometry_ready(key) or not is_instance_valid(p) or not is_instance_valid(target): return false
	if not recovery.guard(task).is_empty() or not Items.held(c,id,"parts"): return false
	# The common recovery guard checks physical leaves. Also reject a fresh
	# opening command before its first animation frame has left zero degrees.
	for frame in recovery.w.reinforcement.DOORS:
		if c.model.flag(recovery.w.reinforcement.DOORS[frame]+"_open"): return false
	if recovery.w.request_context(id,STATIONS[key]).is_empty(): return false
	return Items.aimed(p,target)

func progress(s: Dictionary) -> float:
	return clampf((float(s.get("stage",0))+float(s.get("elapsed",0))/STEP_SECONDS)/STEPS,0,1)

func inputs(delta: float,held: Dictionary):
	if c.model.data.five_day.event!="D4-04": return
	var f=c.model.data.five_day
	for id in held.keys():
		var task=str(held[id].get("task",""))
		if not owns(task): continue
		var hold=f.holds.get(task,{})
		if int(hold.get("actor",0))!=int(id) or not eligible(int(id),task):
			held.erase(id); continue
		var key=TASKS[task]; var s=state(key); s.actor=int(id)
		if int(s.stage)<STEPS:
			s.elapsed=minf(STEP_SECONDS,float(s.elapsed)+clampf(delta,0,.25))
			if float(s.elapsed)>=STEP_SECONDS:
				s.stage=int(s.stage)+1; s.elapsed=0.0
				var target=c.targets.get("five_frame_"+key)
				c.game.sound.spatial("door",target.global_position,-27)
				place_target(key,f)
		# The common Rules.hold_tick adds up to .25 after this call. The
		# unfinished cap leaves .30, so it can never finish an unseated piece.
		hold.progress=TOTAL_SECONDS if complete(task) else minf(TOTAL_SECONDS-.30,TOTAL_SECONDS*progress(s))

func claim(event: String,task: String,who: Dictionary):
	if event!="D4-04" or not owns(task): return
	var hold=c.model.data.five_day.holds.get(task,{}); var id=int(who.get("id",0)); var primary=int(hold.get("actor",0))
	if hold.is_empty() or id<=0 or primary==id or not eligible(id,task): return
	var input=recovery.w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-1))<=.3
	if live and eligible(primary,task): return
	hold.actor=id; recovery.w.inputs.erase(primary)

func finish_guard(task: String) -> String:
	if not owns(task) or c.model.data.five_day.event!="D4-04": return ""
	var why=recovery.guard(task)
	if not why.is_empty(): return why
	for frame in recovery.w.reinforcement.DOORS:
		if c.model.flag(recovery.w.reinforcement.DOORS[frame]+"_open"): return "先让四处入口合实，再完成维修。"
	if complete(task): return ""
	if not geometry_ready(TASKS[task]): return "这处维修固定件尚未就位。"
	return "先把左右轨夹分别扣紧。" if task=="repair_shutter" else "先固定锁座，再将插销推入。"

func amount(key: String,index: int,f: Dictionary) -> float:
	if f.done.has("repair_"+key) or f.world.get("recovery",{}).get(key,false): return 1.0
	var s=f.world.get("recovery",{}).get("work",{}).get(key,{})
	return clampf(float(s.get("stage",0))-float(index)+float(s.get("elapsed",0))/STEP_SECONDS,0,1)

func place_target(key: String,f: Dictionary):
	var task="repair_"+key; var target=c.targets.get("five_frame_"+key)
	if not is_instance_valid(target) or not recovery.w.Rules.available(c.public,recovery.w.Rules.find_task(c.public,task)): return
	var s=f.world.get("recovery",{}).get("work",{}).get(key,{})
	var step=mini(STEPS-1,maxi(0,int(s.get("stage",0))))
	var at=Vector3.ZERO; var title=""
	if key=="shutter":
		# Repair the same garage-facing clamp surface used during fitting.
		# The old far side is obscured by the closed original shutter leaf.
		at=Vector3(-18.22 if step==0 else -14.79,.47,-19.42)
		title="右轨夹 · 校直后扣紧" if step==0 else "左轨夹 · 校直后扣紧"
	else:
		at=recovery.w.reinforcement.inner_work_site(step)
		title="内门 · 固定锁座" if step==0 else "内门 · 推入替换插销"
	target.position=at if key=="inner" else Space.point(c,"A02",at)
	target.set_meta("title",title)

func visuals():
	if c.public.five_day.event!="D4-04": return
	var f=c.public.five_day
	for key in ["shutter","inner"]:
		if not geometry_ready(key): continue
		place_target(key,f)
		for index in recovery.w.reinforcement.bolts[key].size():
			var bolt=recovery.w.reinforcement.bolts[key][index]
			var fitted=amount(key,index%2 if key=="shutter" else 0,f)
			bolt.node.visible=true
			recovery.w.reinforcement.Receivers.seat(bolt,fitted)
		if key=="shutter":
			for index in clamps.size():
				var row=clamps[index]; var fitted=amount(key,index,f); var arm=row.arm.get_ref(); var shoe=row.shoe.get_ref()
				row.node.get_ref().visible=true
				var center=Transform3D(Basis.IDENTITY,Vector3(0,.033,.022))
				var rotation=center*Transform3D(Basis(Vector3.RIGHT,-.55*(1-fitted)),Vector3.ZERO)*center.affine_inverse()
				arm.transform=rotation*row.arm_rest; shoe.transform=rotation*row.shoe_rest
		else:
			var seated=amount(key,0,f); var inserted=amount(key,1,f)
			if recovery.w.reinforcement.builtin_inner_latch():
				# A forced plate lifts at the bottom but still pivots around its
				# upper fasteners; the bolt and guides stay in the same assembly.
				var top=Transform3D(Basis.IDENTITY,Vector3(0,.057,0))
				var bend=top*Transform3D(Basis(Vector3.RIGHT,-.24*(1-seated)),Vector3.ZERO)*top.affine_inverse()
				var retraction=maxf(1-inserted,recovery.w.reinforcement.opening("inner"))
				for title in latch:
					var row=latch[title]; var node=row.node.get_ref(); node.show()
					var pose: Transform3D=row.rest
					if title in ["SlidingPin","ReleaseHandle"]: pose.origin.x+=.025-.14*retraction
					node.transform=bend*pose
				continue
			for title in ["LatchBase","BarSeat-0_065","BarSeat0_065"]:
				var row=latch[title]; var node=row.node.get_ref(); node.show()
				node.transform=Transform3D(Basis(Vector3.BACK,.24*(1-seated)),Vector3(0,0,.04*(1-seated)))*row.rest
			for title in ["SlidingPin","ReleaseHandle"]:
				var row=latch[title]; var node=row.node.get_ref(); node.show(); node.transform=row.rest
				node.position.x+=.14*(1-inserted)
